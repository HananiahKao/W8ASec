import AppKit
import AuthenticationServices
import CryptoKit
import Foundation
import os

/// OAuth 2.0 (authorization code + PKCE) client for Google Calendar read-only access.
///
/// Redirect URI: the app registers the custom URL scheme `w8asec-oauth` (see `W8ASec/Info.plist`,
/// `CFBundleURLTypes`), and the redirect URI used here is `w8asec-oauth:/oauth2redirect`.
/// The user must register this SAME redirect URI on their OAuth client in the Google Cloud
/// console (APIs & Services > Credentials). Note that Google only accepts custom-scheme
/// redirects for certain client types (typically "iOS" clients, which often use the reversed
/// client ID as the scheme); if Google rejects `w8asec-oauth:`, change the scheme in both
/// `Info.plist` and `GoogleOAuthClient.defaultRedirectURI` to the one Google expects.
/// The client ID is supplied at runtime by the caller and is never committed to source.
final class GoogleOAuthClient: NSObject {
    static let redirectScheme = "w8asec-oauth"
    static let defaultRedirectURI = "\(redirectScheme):/oauth2redirect"

    private static let authorizationEndpoint = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    private static let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!
    private static let scope = "https://www.googleapis.com/auth/calendar.readonly"
    /// Refresh slightly before Google's stated expiry so a token never expires mid-request.
    private static let expirySafetyMargin: TimeInterval = 60
    private static let logger = Logger(subsystem: "com.hananiah.W8ASec", category: "GoogleOAuthClient")

    private let clientID: String
    private let redirectURI: String
    private let tokenStore: KeychainTokenStore

    /// Strong reference for the duration of the consent flow; the session's callback never
    /// fires if it is deallocated.
    private var authSession: ASWebAuthenticationSession?
    /// Fallback window for presenting the session when this agent (`LSUIElement`) app has none.
    private var fallbackAnchorWindow: NSWindow?
    /// Coalesces concurrent refreshes into one token-endpoint request.
    private var refreshTask: Task<GoogleOAuthToken, Error>?

    init(clientID: String, redirectURI: String, tokenStore: KeychainTokenStore = KeychainTokenStore()) {
        self.clientID = clientID
        self.redirectURI = redirectURI
        self.tokenStore = tokenStore
        super.init()
    }

    var isConnected: Bool {
        tokenStore.load() != nil
    }

    /// Whether a real OAuth client ID was supplied (the `GOOGLE_OAUTH_CLIENT_ID` build setting).
    /// Without one the connect flow can't work, so the UI shouldn't offer Google Calendar.
    var isConfigured: Bool {
        Self.isUsableClientID(clientID)
    }

    /// Empty/whitespace, or an unexpanded `$(...)` build-setting reference, counts as unset.
    nonisolated static func isUsableClientID(_ clientID: String) -> Bool {
        let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && !trimmed.hasPrefix("$(")
    }

    nonisolated static func isExpired(_ token: GoogleOAuthToken, now: Date) -> Bool {
        now >= token.expiresAt
    }

    // MARK: - Connect

    /// Presents Google's consent screen, exchanges the returned authorization code for tokens,
    /// persists them, and returns them. Throws `.accessDenied` if the user cancels or denies
    /// consent, `.networkFailure` for any other failure.
    func connect() async throws -> GoogleOAuthToken {
        let codeVerifier = Self.makeRandomURLSafeString(byteCount: 32)
        let state = Self.makeRandomURLSafeString(byteCount: 16)
        let authURL = try makeAuthorizationURL(codeChallenge: Self.codeChallenge(for: codeVerifier), state: state)

        let callbackURL = try await presentConsent(authURL: authURL)

        guard let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems else {
            throw ScheduleProviderError.networkFailure
        }
        if let error = items.first(where: { $0.name == "error" })?.value {
            Self.logger.error("Google OAuth consent returned error: \(error, privacy: .public)")
            throw error == "access_denied" ? ScheduleProviderError.accessDenied : ScheduleProviderError.networkFailure
        }
        guard items.first(where: { $0.name == "state" })?.value == state,
              let code = items.first(where: { $0.name == "code" })?.value else {
            Self.logger.error("Google OAuth callback missing code or state mismatch")
            throw ScheduleProviderError.networkFailure
        }

        let (statusCode, response, _) = try await postToTokenEndpoint([
            "code": code,
            "client_id": clientID,
            "redirect_uri": redirectURI,
            "grant_type": "authorization_code",
            "code_verifier": codeVerifier,
        ])
        guard (200..<300).contains(statusCode),
              let response,
              let refreshToken = response.refreshToken else {
            Self.logger.error("Google OAuth code exchange failed (HTTP \(statusCode))")
            throw ScheduleProviderError.networkFailure
        }

        let token = GoogleOAuthToken(
            accessToken: response.accessToken,
            refreshToken: refreshToken,
            expiresAt: Self.expiryDate(expiresIn: response.expiresIn)
        )
        tokenStore.save(token)
        return token
    }

    // MARK: - Access token

    /// Returns a usable access token, refreshing it first if expired.
    ///
    /// - Throws `.accessDenied` if not connected, or if Google definitively rejects the refresh
    ///   token (HTTP 400 `invalid_grant` or 401 `invalid_client`). In that case the stored token
    ///   is cleared so the UI can prompt to reconnect.
    /// - Throws `.networkFailure` for transport errors, server-side (5xx) failures, and any other
    ///   non-2xx refresh response (e.g. 429 rate-limited, 408 timeout, other 4xx error codes); the
    ///   stored token is kept so a transient failure does not disconnect the user.
    func validAccessToken() async throws -> String {
        guard let token = tokenStore.load() else {
            throw ScheduleProviderError.accessDenied
        }
        guard Self.isExpired(token, now: Date()) else {
            return token.accessToken
        }

        if let refreshTask {
            return try await refreshTask.value.accessToken
        }
        let task = Task { try await self.refresh(token) }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value.accessToken
    }

    func disconnect() {
        tokenStore.clear()
    }

    private func refresh(_ token: GoogleOAuthToken) async throws -> GoogleOAuthToken {
        let (statusCode, response, body) = try await postToTokenEndpoint([
            "client_id": clientID,
            "refresh_token": token.refreshToken,
            "grant_type": "refresh_token",
        ])

        if Self.isRevocation(statusCode: statusCode, body: body) {
            // The refresh token was revoked/expired, or the client is invalid. Reconnect needed.
            Self.logger.error("Google OAuth refresh rejected (HTTP \(statusCode)); clearing stored token")
            tokenStore.clear()
            throw ScheduleProviderError.accessDenied
        }
        guard (200..<300).contains(statusCode), let response else {
            Self.logger.error("Google OAuth refresh failed (HTTP \(statusCode))")
            throw ScheduleProviderError.networkFailure
        }

        // Refresh responses normally omit `refresh_token`; carry the existing one forward.
        let refreshed = GoogleOAuthToken(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken ?? token.refreshToken,
            expiresAt: Self.expiryDate(expiresIn: response.expiresIn)
        )
        tokenStore.save(refreshed)
        return refreshed
    }

    /// Whether a failed token-endpoint response definitively means the stored credentials are
    /// dead. Google's error body is `{"error": "<code>", "error_description": "..."}`; only
    /// `400 invalid_grant` (refresh token revoked/expired) and `401 invalid_client` qualify.
    /// Anything else (429, 408, other 4xx codes, unparseable bodies) is treated as transient.
    nonisolated static func isRevocation(statusCode: Int, body: Data) -> Bool {
        guard let error = try? JSONDecoder().decode(TokenErrorResponse.self, from: body).error else {
            return false
        }
        switch (statusCode, error) {
        case (400, "invalid_grant"), (401, "invalid_client"):
            return true
        default:
            return false
        }
    }

    // MARK: - Helpers

    private func makeAuthorizationURL(codeChallenge: String, state: String) throws -> URL {
        var components = URLComponents(url: Self.authorizationEndpoint, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: Self.scope),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
        ]
        guard let url = components?.url else {
            throw ScheduleProviderError.networkFailure
        }
        return url
    }

    private func presentConsent(authURL: URL) async throws -> URL {
        guard let scheme = URL(string: redirectURI)?.scheme else {
            throw ScheduleProviderError.networkFailure
        }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<URL, Error>) in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callback: .customScheme(scheme)
            ) { [weak self] callbackURL, error in
                // ASWebAuthenticationSession invokes this exactly once.
                self?.authSession = nil
                self?.fallbackAnchorWindow = nil
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else if let authError = error as? ASWebAuthenticationSessionError,
                          authError.code == .canceledLogin {
                    continuation.resume(throwing: ScheduleProviderError.accessDenied)
                } else {
                    Self.logger.error("ASWebAuthenticationSession failed: \(String(describing: error), privacy: .public)")
                    continuation.resume(throwing: ScheduleProviderError.networkFailure)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authSession = session

            NSApp.activate()
            if !session.start() {
                authSession = nil
                fallbackAnchorWindow = nil
                continuation.resume(throwing: ScheduleProviderError.networkFailure)
            }
        }
    }

    /// Returns the HTTP status, the decoded success body (2xx only), and the raw body (used to
    /// classify error responses).
    private func postToTokenEndpoint(_ parameters: [String: String]) async throws -> (Int, TokenResponse?, Data) {
        var request = URLRequest(url: Self.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncode(parameters).data(using: .utf8)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            Self.logger.error("Google OAuth token request failed: \(error.localizedDescription, privacy: .public)")
            throw ScheduleProviderError.networkFailure
        }
        guard let http = response as? HTTPURLResponse else {
            throw ScheduleProviderError.networkFailure
        }
        let decoded = (200..<300).contains(http.statusCode)
            ? try? JSONDecoder().decode(TokenResponse.self, from: data)
            : nil
        return (http.statusCode, decoded, data)
    }

    nonisolated private static func expiryDate(expiresIn: Int) -> Date {
        Date().addingTimeInterval(max(0, TimeInterval(expiresIn) - expirySafetyMargin))
    }

    nonisolated private static func formEncode(_ parameters: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return parameters
            .sorted { $0.key < $1.key }
            .map { key, value in
                let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(k)=\(v)"
            }
            .joined(separator: "&")
    }

    nonisolated private static func makeRandomURLSafeString(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        // Apple's CSPRNG failing is itself exceptional; never mask it with a weaker source.
        guard SecRandomCopyBytes(kSecRandomDefault, byteCount, &bytes) == errSecSuccess else {
            preconditionFailure("SecRandomCopyBytes failed")
        }
        return base64URLEncode(Data(bytes))
    }

    nonisolated private static func codeChallenge(for verifier: String) -> String {
        base64URLEncode(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    nonisolated private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

extension GoogleOAuthClient: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        if let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }) {
            return window
        }
        // Agent apps (LSUIElement) frequently have no visible window; supply one.
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.center()
        fallbackAnchorWindow = window
        return window
    }
}

nonisolated private struct TokenErrorResponse: Decodable {
    let error: String
}

nonisolated private struct TokenResponse: Decodable {
    let accessToken: String
    let expiresIn: Int
    let refreshToken: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}
