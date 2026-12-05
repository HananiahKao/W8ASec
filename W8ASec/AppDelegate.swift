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

        let scheduler = DailyPlanScheduler(planManager: planManager) { [weak overlayController] status in
            if status == .freeTime {
                overlayController?.dismiss()
            } else {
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
        breakScheduler?.stop()
        dailyPlanScheduler?.stop()
        dailyPlanOverlayWindowController?.dismiss()
    }

    private func handleMacDidWake() {
        breakOverlayWindowController?.forceDismiss()
        breakScheduler?.start()
        dailyPlanOverlayWindowController?.dismiss()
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
