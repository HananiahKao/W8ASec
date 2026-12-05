import Foundation
import os

/// `CalendarProvider` backed by the Google Calendar API v3.
///
/// Every failure surfaces as a `ScheduleProviderError`: `.accessDenied` (not connected, or the
/// refresh token was revoked; prompt the user to reconnect) or `.networkFailure` (transport
/// error, non-2xx response, or undecodable payload). Nothing here crashes on API hiccups.
final class GoogleCalendarProvider: CalendarProvider {
    let providerID = "google"

    private static let baseURL = URL(string: "https://www.googleapis.com/calendar/v3")!
    private static let logger = Logger(subsystem: "com.hananiah.W8ASec", category: "GoogleCalendarProvider")

    private let oauthClient: GoogleOAuthClient

    init(oauthClient: GoogleOAuthClient) {
        self.oauthClient = oauthClient
    }

    func requestAccess() async -> Bool {
        if oauthClient.isConnected { return true }
        do {
            _ = try await oauthClient.connect()
            return true
        } catch {
            return false
        }
    }

    /// Today's events across all calendars the user has selected (shown) in Google Calendar.
    /// Each item's `calendarIdentifier` is the Google calendar ID, matching `calendars()`.
    func fetchTodayEvents() async throws -> [ScheduleItem] {
        let token = try await oauthClient.validAccessToken()

        let startOfDay = Calendar.current.startOfDay(for: Date())
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: startOfDay)
            ?? startOfDay.addingTimeInterval(86_400)

        let calendarIDs = try await fetchCalendarList(token: token)
            .filter { $0.selected == true }
            .map(\.id)

        let items = try await Self.collectItems(calendarIDs: calendarIDs) { calendarID in
            let events = try await self.fetchEvents(calendarID: calendarID, from: startOfDay, to: endOfDay, token: token)
            return events.compactMap { Self.scheduleItem(from: $0, calendarID: calendarID) }
        }
        return items.sorted { ($0.startTime ?? .distantPast) < ($1.startTime ?? .distantPast) }
    }

    /// Fetches each calendar independently: one failing calendar (e.g. a shared calendar whose
    /// access was revoked) is logged and skipped so it can't break sync for all the others. If
    /// EVERY calendar fails, the first error is rethrown instead of returning an empty success —
    /// otherwise a total outage/revocation would silently look like an empty day.
    static func collectItems(
        calendarIDs: [String],
        fetch: (String) async throws -> [ScheduleItem]
    ) async throws -> [ScheduleItem] {
        var items: [ScheduleItem] = []
        var firstError: Error?
        var succeededCount = 0
        for calendarID in calendarIDs {
            do {
                items += try await fetch(calendarID)
                succeededCount += 1
            } catch {
                logger.error("Skipping Google calendar after fetch failure: \(String(describing: error), privacy: .public)")
                if firstError == nil { firstError = error }
            }
        }
        if succeededCount == 0, let firstError {
            throw firstError
        }
        return items
    }

    func calendars() async throws -> [ScheduleCalendar] {
        let token = try await oauthClient.validAccessToken()
        return try await fetchCalendarList(token: token).map { entry in
            ScheduleCalendar(id: entry.id, title: entry.summaryOverride ?? entry.summary ?? entry.id)
        }
    }

    // MARK: - API calls

    private func fetchCalendarList(token: String) async throws -> [CalendarListEntry] {
        var entries: [CalendarListEntry] = []
        var pageToken: String?
        repeat {
            var query = [URLQueryItem(name: "minAccessRole", value: "reader")]
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: CalendarListResponse = try await get(
                path: ["users", "me", "calendarList"],
                query: query,
                token: token
            )
            entries += page.items ?? []
            pageToken = page.nextPageToken
        } while pageToken != nil
        return entries
    }

    private func fetchEvents(calendarID: String, from start: Date, to end: Date, token: String) async throws -> [GoogleEvent] {
        var events: [GoogleEvent] = []
        var pageToken: String?
        repeat {
            var query = [
                URLQueryItem(name: "timeMin", value: Self.utcTimestamp(start)),
                URLQueryItem(name: "timeMax", value: Self.utcTimestamp(end)),
                URLQueryItem(name: "singleEvents", value: "true"),
                URLQueryItem(name: "orderBy", value: "startTime"),
            ]
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let page: EventsResponse = try await get(
                path: ["calendars", calendarID, "events"],
                query: query,
                token: token
            )
            events += page.items ?? []
            pageToken = page.nextPageToken
        } while pageToken != nil
        return events
    }

    /// Performs an authorized GET and decodes the JSON body. Maps every failure mode to
    /// `ScheduleProviderError.networkFailure`.
    private func get<Response: Decodable>(path: [String], query: [URLQueryItem], token: String) async throws -> Response {
        // Calendar IDs contain `@` and `#`; append each component so it is percent-encoded.
        let url = path.reduce(Self.baseURL) { $0.appending(path: $1, directoryHint: .notDirectory) }
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw ScheduleProviderError.networkFailure
        }
        components.queryItems = query
        guard let requestURL = components.url else {
            throw ScheduleProviderError.networkFailure
        }

        var request = URLRequest(url: requestURL)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            Self.logger.error("Google Calendar request failed: \(error.localizedDescription, privacy: .public)")
            throw ScheduleProviderError.networkFailure
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            Self.logger.error("Google Calendar request returned HTTP \(status)")
            throw ScheduleProviderError.networkFailure
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            Self.logger.error("Google Calendar response decode failed: \(error.localizedDescription, privacy: .public)")
            throw ScheduleProviderError.networkFailure
        }
    }

    // MARK: - Mapping

    /// `nil` for cancelled events and for all-day events. All-day events carry a `date`-only
    /// `start` (no `dateTime`) and would otherwise become midnight-to-midnight `TimeBlock`s that,
    /// with the `.blocking` default, shield the whole day — so they're skipped entirely.
    nonisolated static func scheduleItem(from event: GoogleEvent, calendarID: String) -> ScheduleItem? {
        guard event.status != "cancelled" else { return nil }
        guard !isAllDay(event) else { return nil }
        return ScheduleItem(
            id: "\(calendarID)#\(event.id)",
            kind: .event,
            title: event.summary ?? "(No title)",
            startTime: event.start.flatMap(date(from:)),
            endTime: event.end.flatMap(date(from:)),
            calendarIdentifier: calendarID
        )
    }

    nonisolated static func isAllDay(_ event: GoogleEvent) -> Bool {
        event.start?.dateTime == nil && event.start?.date != nil
    }

    /// Timed events carry `dateTime` (RFC 3339); all-day events carry only `date` (yyyy-MM-dd),
    /// which is interpreted as local midnight.
    nonisolated private static func date(from eventDate: GoogleEventDate) -> Date? {
        if let dateTime = eventDate.dateTime {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: dateTime) { return date }
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return formatter.date(from: dateTime)
        }
        if let day = eventDate.date {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = .current
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.date(from: day)
        }
        return nil
    }

    /// UTC (`Z`) timestamps avoid a `+hh:mm` offset, whose `+` would not be percent-encoded
    /// by `URLComponents` and would be read by Google as a space.
    nonisolated private static func utcTimestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: date)
    }
}

// MARK: - API DTOs

nonisolated private struct CalendarListResponse: Decodable {
    let items: [CalendarListEntry]?
    let nextPageToken: String?
}

nonisolated private struct CalendarListEntry: Decodable {
    let id: String
    let summary: String?
    let summaryOverride: String?
    let selected: Bool?
}

nonisolated struct EventsResponse: Decodable {
    let items: [GoogleEvent]?
    let nextPageToken: String?
}

nonisolated struct GoogleEvent: Decodable {
    let id: String
    let status: String?
    let summary: String?
    let start: GoogleEventDate?
    let end: GoogleEventDate?
}

nonisolated struct GoogleEventDate: Decodable {
    let date: String?
    let dateTime: String?
}
