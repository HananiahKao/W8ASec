import SwiftUI

/// Lets the user choose which calendar source (Apple or Google) feeds the daily plan, connect
/// Google Calendar when needed, and set a per-calendar default `TimeBlock.Mode` for newly-synced
/// events.
struct CalendarProviderSettingsView: View {
    private let calendarProviderFactory: CalendarProviderFactory
    private let googleOAuthClient: GoogleOAuthClient
    private let defaultModeStore: CalendarDefaultModeStore

    @State private var activeProviderID: String
    @State private var isGoogleConnected: Bool
    @State private var isConnecting = false
    @State private var connectError: String?
    @State private var calendars: [ScheduleCalendar] = []
    @State private var modes: [String: TimeBlock.Mode] = [:]
    @State private var isLoadingCalendars = false
    @State private var loadError: String?

    init(
        calendarProviderFactory: CalendarProviderFactory? = nil,
        googleOAuthClient: GoogleOAuthClient? = nil,
        defaultModeStore: CalendarDefaultModeStore = CalendarDefaultModeStore()
    ) {
        let client = googleOAuthClient ?? GoogleOAuthClient(
            clientID: "",
            redirectURI: GoogleOAuthClient.defaultRedirectURI
        )
        let factory = calendarProviderFactory ?? CalendarProviderFactory(googleOAuthClient: client)

        self.googleOAuthClient = client
        self.calendarProviderFactory = factory
        self.defaultModeStore = defaultModeStore
        _activeProviderID = State(initialValue: factory.activeProviderID)
        _isGoogleConnected = State(initialValue: client.isConnected)
    }

    @Environment(\.dismiss) private var dismiss

    private var isGoogleConfigured: Bool {
        googleOAuthClient.isConfigured
    }

    var body: some View {
        Form {
            Section("Calendar Source") {
                Picker("Calendar Source", selection: $activeProviderID) {
                    Text("Apple Calendar").tag("apple")
                    // Without a configured OAuth client ID the Google connect flow can't work, so
                    // don't offer it — unless it's already the persisted choice, in which case
                    // the tag must stay so the picker's selection remains valid.
                    if isGoogleConfigured || activeProviderID == "google" {
                        Text("Google Calendar").tag("google")
                    }
                }

                if !isGoogleConfigured {
                    Text("Google Calendar is unavailable: configure GOOGLE_OAUTH_CLIENT_ID to enable it.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if isGoogleConfigured && activeProviderID == "google" && !isGoogleConnected {
                    VStack(alignment: .leading, spacing: 8) {
                        Button(action: connectGoogle) {
                            if isConnecting {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Text("Connect Google Calendar")
                            }
                        }
                        .disabled(isConnecting)

                        if let connectError {
                            Text(connectError)
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                }
            }

            Section("Calendars") {
                if activeProviderID == "google" && !isGoogleConnected {
                    Text("Connect Google Calendar to see your calendars.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else if isLoadingCalendars {
                    ProgressView()
                } else if let loadError {
                    Text(loadError)
                        .font(.caption)
                        .foregroundColor(.red)
                } else if calendars.isEmpty {
                    Text("No calendars found.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(calendars) { calendar in
                        HStack {
                            Text(calendar.title)
                            Spacer()
                            Picker("", selection: modeBinding(for: calendar.id)) {
                                Text("Block").tag(TimeBlock.Mode.blocking)
                                Text("Allow").tag(TimeBlock.Mode.allowed)
                            }
                            .labelsHidden()
                            .frame(width: 140)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("Calendar & Defaults")
        .toolbar {
            // `NavigationStack` on macOS doesn't reliably render its own back affordance in a
            // plain titled settings window — there's no sidebar/column for it to appear in the
            // way it does in a split-view app. An explicit button guarantees one exists.
            ToolbarItem(placement: .navigation) {
                Button {
                    dismiss()
                } label: {
                    Label("Back", systemImage: "chevron.left")
                }
            }
        }
        .task(id: activeProviderID) {
            await loadCalendars(for: activeProviderID)
        }
    }

    private func modeBinding(for calendarIdentifier: String) -> Binding<TimeBlock.Mode> {
        Binding(
            get: { modes[calendarIdentifier] ?? defaultModeStore.defaultMode(for: calendarIdentifier) },
            set: { newValue in
                modes[calendarIdentifier] = newValue
                defaultModeStore.setDefaultMode(newValue, for: calendarIdentifier)
            }
        )
    }

    private func connectGoogle() {
        connectError = nil
        isConnecting = true
        Task {
            do {
                _ = try await googleOAuthClient.connect()
                isConnecting = false
                isGoogleConnected = true
                await loadCalendars(for: activeProviderID)
            } catch {
                isConnecting = false
                connectError = "Could not connect to Google Calendar. Please try again."
            }
        }
    }

    /// Fetches the calendars for `providerID` (the value `activeProviderID` had when this load
    /// was kicked off) and persists it as the factory's active choice. Every state write is
    /// guarded by a cancellation check so a slow, superseded fetch (e.g. after rapidly switching
    /// providers) can't clobber the result of a later one.
    private func loadCalendars(for providerID: String) async {
        calendarProviderFactory.activeProviderID = providerID
        isGoogleConnected = googleOAuthClient.isConnected
        loadError = nil

        // Google's "connect" is a deliberate, user-initiated button above; don't fetch (and
        // don't let `requestAccess()` silently kick off a consent flow) until connected.
        if providerID == "google" && !isGoogleConnected {
            calendars = []
            return
        }

        isLoadingCalendars = true
        defer { isLoadingCalendars = false }

        let provider = calendarProviderFactory.active()

        if providerID == "apple" {
            let granted = await provider.requestAccess()
            guard !Task.isCancelled else { return }
            guard granted else {
                calendars = []
                loadError = "Calendar access is needed to show your calendars."
                return
            }
        }

        do {
            let fetched = try await provider.calendars()
            guard !Task.isCancelled else { return }
            calendars = fetched
            for calendar in fetched where modes[calendar.id] == nil {
                modes[calendar.id] = defaultModeStore.defaultMode(for: calendar.id)
            }
        } catch {
            guard !Task.isCancelled else { return }
            calendars = []
            loadError = (error as? ScheduleProviderError) == .accessDenied
                ? "Connect Google Calendar to see your calendars."
                : "Could not load calendars."
        }
    }
}

#Preview {
    CalendarProviderSettingsView()
}
