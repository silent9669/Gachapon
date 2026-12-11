// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Observation
import Sparkle

@MainActor @Observable final class SparkleUpdaterService: NSObject, AppUpdating, SPUUpdaterDelegate {
    private(set) var canCheckForUpdates = false
    private var automaticChecks = false
    private var automaticDownloads = false
    var isInstallingUpdate: Bool { gate?.isInstallingUpdate ?? false }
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
    }

    func checkForUpdates() {
        if canCheckForUpdates && controller.updater.canCheckForUpdates { controller.checkForUpdates(nil) }
    }

    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
        untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        gate?.postponeRelaunch(installHandler) ?? true
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) { gate?.installationAborted() }
}
