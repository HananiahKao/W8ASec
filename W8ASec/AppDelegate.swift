import AppKit
import SwiftUI
import Combine
import ServiceManagement

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    static var shared: AppDelegate?

    var breakScheduler: BreakScheduler?
    var breakOverlayWindowController: BreakOverlayWindowController?
    var settingsWindowController: SettingsWindowController?

    var googleOAuthClient: GoogleOAuthClient?
    var calendarProviderFactory: CalendarProviderFactory?
    var dailyPlanManager: DailyPlanManager?
    var dailyPlanScheduler: DailyPlanScheduler?
    var dailyPlanOverlayWindowController: DailyPlanOverlayWindowController?
    var dailyPlanWindowController: DailyPlanWindowController?

    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var planChangeSubscription: AnyCancellable?
    /// True while `breakScheduler` is stopped because a daily-plan overlay is showing, so it's only
    /// resumed when WE paused it (not reset on an initial `.freeTime`, nor restarted while asleep).
    private var isBreakSchedulerPausedForDailyPlan = false
    private var isAsleep = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self

        breakOverlayWindowController = BreakOverlayWindowController()
        settingsWindowController = SettingsWindowController()

        breakScheduler = BreakScheduler { [weak self] in
            self?.breakOverlayWindowController?.show()
        }

        breakScheduler?.start()

        setupDailyPlan()
        setupSleepWakeHandlers()
    }

    private func setupDailyPlan() {
        // The real Google Cloud OAuth client ID is supplied at build time via the
        // GOOGLE_OAUTH_CLIENT_ID build setting (see Info.plist's GoogleOAuthClientID key), never
        // hardcoded here. Until a real client is configured, this is empty and Google Calendar
        // connect attempts simply fail — Apple Calendar remains fully functional.
        let clientID = Bundle.main.object(forInfoDictionaryKey: "GoogleOAuthClientID") as? String ?? ""
        let oauthClient = GoogleOAuthClient(clientID: clientID, redirectURI: GoogleOAuthClient.defaultRedirectURI)
        let providerFactory = CalendarProviderFactory(googleOAuthClient: oauthClient)
        let planManager = DailyPlanManager()
        let overlayController = DailyPlanOverlayWindowController(
            planManager: planManager,
            calendarProviderFactory: providerFactory
        )
        let editWindowController = DailyPlanWindowController(
            planManager: planManager,
            calendarProviderFactory: providerFactory
        )

        let scheduler = DailyPlanScheduler(planManager: planManager) { [weak self, weak overlayController] status in
            if status == .freeTime {
                overlayController?.dismiss()
                self?.resumeBreakSchedulerAfterDailyPlan()
            } else {
                self?.pauseBreakSchedulerForDailyPlan()
                overlayController?.show(for: status)
            }
        }

        overlayController.onPlanChanged = { [weak scheduler] in
            scheduler?.evaluateNow()
        }

        googleOAuthClient = oauthClient
        calendarProviderFactory = providerFactory
        dailyPlanManager = planManager
        dailyPlanScheduler = scheduler
        dailyPlanOverlayWindowController = overlayController
        dailyPlanWindowController = editWindowController

        // Edits made from the non-forced "Edit Today's Plan" window (or the forced overlay's
        // "Commit Plan") don't go through `onPlanChanged`, so re-evaluate on every plan change
        // instead of waiting up to the scheduler's ~20s tick. `@Published` publishes from
        // `willSet`, so `planManager.plan` itself hasn't been updated yet inside the sink;
        // hop to the next run loop turn before calling `evaluateNow()` so it reads current state.
        planChangeSubscription = planManager.$plan.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.dailyPlanScheduler?.evaluateNow()
            }
        }

        scheduler.start()
    }

    /// The break overlay and the daily-plan overlay both drive global AppKit state (presentation
    /// options, key window, cursor) without knowing about each other, so no break may fire while a
    /// daily-plan overlay is up.
    private func pauseBreakSchedulerForDailyPlan() {
        guard !isBreakSchedulerPausedForDailyPlan else { return }
        isBreakSchedulerPausedForDailyPlan = true
        breakScheduler?.stop()
    }

    private func resumeBreakSchedulerAfterDailyPlan() {
        guard isBreakSchedulerPausedForDailyPlan else { return }
        isBreakSchedulerPausedForDailyPlan = false
        // While asleep the break scheduler is stopped for sleep; wake restarts it.
        guard !isAsleep else { return }
        breakScheduler?.start()
    }

    private func setupSleepWakeHandlers() {
        let workspace = NSWorkspace.shared

        sleepObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: workspace,
            queue: OperationQueue.main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleMacWillSleep()
            }
        }

        wakeObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: workspace,
            queue: OperationQueue.main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleMacDidWake()
            }
        }
    }

    private func handleMacWillSleep() {
        isAsleep = true
        breakScheduler?.stop()
        dailyPlanScheduler?.stop()
        dailyPlanOverlayWindowController?.forceDismiss()
    }

    private func handleMacDidWake() {
        isAsleep = false
        breakOverlayWindowController?.forceDismiss()
        dailyPlanOverlayWindowController?.forceDismiss()
        // Clear the pause flag: `dailyPlanScheduler.start()` below re-evaluates from scratch and
        // synchronously re-pauses the break scheduler if an overlay status is current.
        isBreakSchedulerPausedForDailyPlan = false
        breakScheduler?.start()
        dailyPlanScheduler?.start()
    }


    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    deinit {
        if let observer = sleepObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = wakeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
