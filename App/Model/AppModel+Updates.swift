// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import Foundation
import Observation
import LauncherCore

@MainActor protocol AppUpdating: AnyObject {
    var canCheckForUpdates: Bool { get }
    var automaticallyChecksForUpdates: Bool { get set }
    var automaticallyDownloadsUpdates: Bool { get set }
    var isInstallingUpdate: Bool { get }
    /// The downloaded version that installs when Gachapon quits, or right away with `installReadyUpdate`.
    var readyUpdateVersion: String? { get }
    func start(isBusy: @escaping @MainActor () -> Bool)
    func checkForUpdates()
    func installReadyUpdate()
}

/// Preview and test models never create Sparkle's controller or perform checks.
@MainActor @Observable final class InertAppUpdater: AppUpdating {
    let canCheckForUpdates = false
    let isInstallingUpdate = false
    let readyUpdateVersion: String? = nil
    var automaticallyChecksForUpdates = false
    var automaticallyDownloadsUpdates = false
    func start(isBusy: @escaping @MainActor () -> Bool) {}
    func checkForUpdates() {}
    func installReadyUpdate() {}
}

@MainActor extension AppModel {
    var canCheckForUpdates: Bool { updater.canCheckForUpdates }
    var automaticallyChecksForUpdates: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }
    var automaticallyDownloadsUpdates: Bool {
        get { updater.automaticallyDownloadsUpdates }
        set { updater.automaticallyDownloadsUpdates = newValue }
    }
    func checkForUpdates() {
        guard canCheckForUpdates else { return }
        updater.checkForUpdates()
    }

    var readyUpdateVersion: String? { updater.readyUpdateVersion }
    func installReadyUpdate() { updater.installReadyUpdate() }

    func canBeginGameOrRuntimeOperation(allowingCatalogID: String? = nil) -> Bool {
        // A version switch installs its paired helpers too, so every item of its plan may start.
        if let mutation = runtimeCatalogMutationID, mutation != allowingCatalogID {
            guard let id = allowingCatalogID,
                runtimeSetupChains["catalog-" + mutation]?.plan.items.contains(where: { $0.id == id }) == true else { return false }
        }
        guard languageRestart == nil, !updater.isInstallingUpdate else {
            show(LauncherError.busy("Application update is installing"))
            return false
        }
        return true
    }

    /// Reservations outlive UI progress and keep draining or recovering work safe.
    var isBusyForUpdates: Bool {
        runtimeCatalogMutationID != nil || languageRestart != nil || isStarting || launchSlotOwner != nil || liveSessionGameName != nil ||
            launchStates.values.contains { if case .recoveryNeeded = $0 { true } else { false } } ||
            isGameOperationRunning || isRuntimeOperationRunning || consentRequest != nil || importState != nil ||
            runtimeSetupProgress.values.contains { if case .installing = $0 { true } else { false } }
    }
}

/// Sparkle's install handler is single-use. Re-read reservations on delivery,
/// since another operation may have started since the idle notification.
@MainActor @Observable final class UpdateRelaunchGate {
    let isBusy: @MainActor () -> Bool
    @ObservationIgnored private var pendingRelaunch: (() -> Void)?
    private(set) var isInstallingUpdate = false
    init(isBusy: @escaping @MainActor () -> Bool) { self.isBusy = isBusy }

    func postponeRelaunch(_ resume: @escaping () -> Void) -> Bool {
        guard isBusy() else { isInstallingUpdate = true; return false }
        pendingRelaunch = resume
        refresh()
        return true
    }

    func refresh() {
        guard pendingRelaunch != nil else { return }
        let busy = withObservationTracking { isBusy() } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.refresh() }
        }
        guard !busy else { return }
        let resume = pendingRelaunch
        pendingRelaunch = nil
        isInstallingUpdate = true
        resume?()
    }

    func installationAborted() {
        pendingRelaunch = nil
        isInstallingUpdate = false
    }
}
