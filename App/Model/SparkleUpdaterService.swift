// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import Observation
import Sparkle

@MainActor @Observable final class SparkleUpdaterService: NSObject, AppUpdating, SPUUpdaterDelegate {
    private(set) var canCheckForUpdates = false
    private var automaticChecks = false
    private var automaticDownloads = false
    var isInstallingUpdate: Bool { gate?.isInstallingUpdate ?? false }
    private(set) var readyUpdateVersion: String?
    @ObservationIgnored private var installReady: (() -> Void)?
    /// Returning to Gachapon looks for a new version, at most this often.
    private nonisolated static let activationInterval: TimeInterval = 15 * 60
    @ObservationIgnored private var gate: UpdateRelaunchGate?
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private lazy var controller = SPUStandardUpdaterController(startingUpdater: false,
        updaterDelegate: self, userDriverDelegate: nil)

    var automaticallyChecksForUpdates: Bool {
        get { automaticChecks }
        set { controller.updater.automaticallyChecksForUpdates = newValue; automaticChecks = newValue }
    }
    /// Downloads in the background and installs when Gachapon quits.
    var automaticallyDownloadsUpdates: Bool {
        get { automaticDownloads }
        set { controller.updater.automaticallyDownloadsUpdates = newValue; automaticDownloads = newValue }
    }

    static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }
    static func permitsStartup(environment: [String: String], testBundleLoaded: Bool,
        debugBuild: Bool = SparkleUpdaterService.isDebugBuild) -> Bool {
        !debugBuild && !testBundleLoaded && environment["XCTestConfigurationFilePath"] == nil && environment["XCTestBundlePath"] == nil
    }

    func start(isBusy: @escaping @MainActor () -> Bool) {
        guard gate == nil, Self.permitsStartup(environment: ProcessInfo.processInfo.environment,
            testBundleLoaded: NSClassFromString("XCTestCase") != nil || NSClassFromString("XCTest.XCTestCase") != nil) else { return }
        gate = UpdateRelaunchGate(isBusy: isBusy)
        observations = [
            controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.canCheckForUpdates = self.controller.updater.canCheckForUpdates
                }
            },
            controller.updater.observe(\.automaticallyChecksForUpdates, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.automaticChecks = self.controller.updater.automaticallyChecksForUpdates
                }
            },
            controller.updater.observe(\.automaticallyDownloadsUpdates, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.automaticDownloads = self.controller.updater.automaticallyDownloadsUpdates
                }
            }
        ]
        controller.startUpdater()
        NotificationCenter.default.addObserver(self, selector: #selector(checkInBackground), name: NSApplication.didBecomeActiveNotification, object: nil)
        // Startup still counts as busy until the model's start returns.
        Task { checkInBackground() }
    }

    /// Quietly, and only with automatic checks on and nothing running.
    @objc private func checkInBackground() {
        let updater = controller.updater
        guard updater.automaticallyChecksForUpdates, !updater.sessionInProgress, readyUpdateVersion == nil, gate?.isBusy() == false,
              Self.isDue(last: updater.lastUpdateCheckDate, now: .now) else { return }
        updater.checkForUpdatesInBackground()
    }

    nonisolated static func isDue(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return abs(now.timeIntervalSince(last)) >= activationInterval
    }

    func installReadyUpdate() {
        // A running game or download delays it; the gate installs once everything is done.
        guard let gate, let installReady, !gate.postponeRelaunch(installReady) else { return }
        installReady()
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        installReady = immediateInstallHandler
        readyUpdateVersion = item.displayVersionString
        return true
    }

    func checkForUpdates() {
        if canCheckForUpdates && controller.updater.canCheckForUpdates { controller.checkForUpdates(nil) }
    }

    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
        untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        gate?.postponeRelaunch(installHandler) ?? true
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        gate?.installationAborted()
        installReady = nil; readyUpdateVersion = nil
    }
}
