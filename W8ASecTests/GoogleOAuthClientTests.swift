import Testing
import Foundation
@testable import W8ASec

struct GoogleOAuthClientTests {
    @Test func tokenIsExpiredWhenExpiresAtIsInThePast() {
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(-10))
        #expect(GoogleOAuthClient.isExpired(token, now: Date()) == true)
    }

    @Test func tokenIsNotExpiredWhenExpiresAtIsInTheFuture() {
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600))
        #expect(GoogleOAuthClient.isExpired(token, now: Date()) == false)
    }

    @Test func keychainTokenStoreRoundTripsAndClears() {
        let store = KeychainTokenStore(service: "com.w8asec.google-oauth.test.\(UUID().uuidString)")
        #expect(store.load() == nil)
        let token = GoogleOAuthToken(accessToken: "a", refreshToken: "r", expiresAt: Date().addingTimeInterval(3600))
        store.save(token)
        #expect(store.load() == token)
        store.clear()
        #expect(store.load() == nil)
    }

    private func body(_ error: String) -> Data {
        Data(#"{"error":"\#(error)","error_description":"x"}"#.utf8)
    }

    @Test func invalidGrantOn400IsRevocation() {
        #expect(GoogleOAuthClient.isRevocation(statusCode: 400, body: body("invalid_grant")) == true)
    }

    @Test func invalidClientOn401IsRevocation() {
        #expect(GoogleOAuthClient.isRevocation(statusCode: 401, body: body("invalid_client")) == true)
    }

    @Test func transientOrOtherFailuresAreNotRevocation() {
        #expect(GoogleOAuthClient.isRevocation(statusCode: 429, body: body("rate_limit_exceeded")) == false)
        #expect(GoogleOAuthClient.isRevocation(statusCode: 408, body: Data()) == false)
        #expect(GoogleOAuthClient.isRevocation(statusCode: 400, body: body("invalid_request")) == false)
        #expect(GoogleOAuthClient.isRevocation(statusCode: 400, body: Data("not json".utf8)) == false)
        #expect(GoogleOAuthClient.isRevocation(statusCode: 500, body: body("invalid_grant")) == false)
        #expect(GoogleOAuthClient.isRevocation(statusCode: 401, body: body("invalid_grant")) == false)
    }

    @Test func clientIDConfiguredOnlyWhenNonEmptyAndExpanded() {
        #expect(GoogleOAuthClient.isUsableClientID("") == false)
        #expect(GoogleOAuthClient.isUsableClientID("   ") == false)
        #expect(GoogleOAuthClient.isUsableClientID("$(GOOGLE_OAUTH_CLIENT_ID)") == false)
        #expect(GoogleOAuthClient.isUsableClientID("1234-abc.apps.googleusercontent.com") == true)
    }
}
