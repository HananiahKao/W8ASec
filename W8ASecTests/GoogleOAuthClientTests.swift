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
}
