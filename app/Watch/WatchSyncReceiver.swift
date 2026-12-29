import ClockCore
import Foundation
import os
import WatchConnectivity
import WatchKit
import WidgetKit

private let syncLog = Logger(subsystem: "com.pangmiclock", category: "watch-receiver")

/// Receives `WatchSyncEnvelope` updates from the paired iPhone via `WatchConnectivity`,
/// writes them into the watch's isolated App Group, and completes background WC tasks cleanly (spec §8a.3).
@MainActor
@Observable
final class WatchSyncReceiver: NSObject {
    static let shared = WatchSyncReceiver()

    private(set) var lastSyncedAt: Date?
    private(set) var isReachable = false
    var onEnvelopeApplied: (@MainActor (WatchSyncEnvelope) -> Void)?

    private var pendingBackgroundTasks: [WKWatchConnectivityRefreshBackgroundTask] = []

    private override init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
            isReachable = session.isReachable
            if !session.receivedApplicationContext.isEmpty {
                ingest(session.receivedApplicationContext)
            }
        }
    }

    func handleBackgroundTask(_ task: WKWatchConnectivityRefreshBackgroundTask) {
        pendingBackgroundTasks.append(task)
        completeBackgroundTasksIfReady()
    }

    private func completeBackgroundTasksIfReady() {
        guard !pendingBackgroundTasks.isEmpty else { return }
        if !WCSession.isSupported() || !WCSession.default.hasContentPending {
            let tasks = pendingBackgroundTasks
            pendingBackgroundTasks.removeAll()
            for task in tasks {
                task.setTaskCompletedWithSnapshot(false)
            }
        }
    }

    private func ingest(_ payload: [String: Any]) {
        apply(envelope: WatchSyncEnvelope.decode(from: payload))
    }

    private func apply(envelope: WatchSyncEnvelope?) {
        guard let envelope else {
            syncLog.debug("Ignored unrecognized WatchConnectivity payload")
            completeBackgroundTasksIfReady()
            return
        }
        envelope.applyToWatch(store: .shared())
        lastSyncedAt = envelope.sentAt
        onEnvelopeApplied?(envelope)
        WidgetCenter.shared.reloadAllTimelines()
        completeBackgroundTasksIfReady()
    }
}

extension WatchSyncReceiver: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let reachable = session.isReachable
        let envelope = session.receivedApplicationContext.isEmpty
            ? nil
            : WatchSyncEnvelope.decode(from: session.receivedApplicationContext)
        Task { @MainActor in
            self.isReachable = reachable
            if let envelope {
                self.apply(envelope: envelope)
            } else {
                self.completeBackgroundTasksIfReady()
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            self.isReachable = reachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let envelope = WatchSyncEnvelope.decode(from: applicationContext)
        Task { @MainActor in
            self.apply(envelope: envelope)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let envelope = WatchSyncEnvelope.decode(from: userInfo)
        Task { @MainActor in
            self.apply(envelope: envelope)
        }
    }

    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        Task { @MainActor in
            self.completeBackgroundTasksIfReady()
        }
    }
}
