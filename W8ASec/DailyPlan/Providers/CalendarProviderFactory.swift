import Foundation

/// Chooses which `CalendarProvider` the daily plan reads from. The choice ("apple" or "google")
/// is persisted in `userDefaults` under `key`; an unset key means "apple".
final class CalendarProviderFactory {
    private let userDefaults: UserDefaults
    private let key: String
    private let googleOAuthClient: GoogleOAuthClient

    init(
        userDefaults: UserDefaults = .standard,
        key: String = "dailyPlan.activeCalendarProvider",
        googleOAuthClient: GoogleOAuthClient
    ) {
        self.userDefaults = userDefaults
        self.key = key
        self.googleOAuthClient = googleOAuthClient
    }

    /// "apple" (default) or "google".
    var activeProviderID: String {
        get { userDefaults.string(forKey: key) ?? "apple" }
        set { userDefaults.set(newValue, forKey: key) }
    }

    /// A provider for the persisted choice. Apple gets a fresh `EventKitCalendarProvider`; Google
    /// reuses the injected `GoogleOAuthClient` so token state is shared.
    func active() -> CalendarProvider {
        if activeProviderID == "apple" {
            return EventKitCalendarProvider()
        }
        return GoogleCalendarProvider(oauthClient: googleOAuthClient)
    }
}
