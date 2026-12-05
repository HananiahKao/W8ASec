import Testing
import Foundation
@testable import W8ASec

struct CalendarProviderFactoryTests {
    @Test func defaultsToApple() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let factory = CalendarProviderFactory(userDefaults: defaults, googleOAuthClient: GoogleOAuthClient(clientID: "x", redirectURI: "y"))
        #expect(factory.activeProviderID == "apple")
        #expect(factory.active() is EventKitCalendarProvider)
    }

    @Test func settingGoogleSwitchesActiveProvider() {
        let defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        let factory = CalendarProviderFactory(userDefaults: defaults, googleOAuthClient: GoogleOAuthClient(clientID: "x", redirectURI: "y"))
        factory.activeProviderID = "google"
        #expect(factory.active() is GoogleCalendarProvider)
    }
}
