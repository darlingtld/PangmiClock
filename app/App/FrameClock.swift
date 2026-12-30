import Combine
import DialKit
import QuartzCore
import SwiftUI
import UIKit

/// Frame clock on `UIUpdateLink` (iOS 18+) or `CADisplayLink` (iOS 15-17) with tiered frame rates (spec §9.5).
@MainActor
final class FrameClock: ObservableObject {
    enum Tier: Equatable {
        /// Finger on the Rehaut: 80-120 Hz.
        case scrubbing
        /// Passive with the 8 Hz sweep: 24-30 Hz.
        case passive
        /// Low Power, serious thermal state, Reduce Motion, or always-on on battery: 1 Hz tick.
        case nightstand
    }

    /// Set while the screen is held on without power (Keep Screen On: Always, unplugged).
    var batteryThrottle = false { didSet { if batteryThrottle != oldValue { apply() } } }
    /// Pauses the display link whenever the scene is inactive or backgrounded to save battery.
    var isActive = true { didSet { if isActive != oldValue { apply() } } }

    private(set) var now = Date()
    /// Monotonic seconds driving ambient weather motion.
    private(set) var phase: Double = 0
    var tier: Tier = .passive { didSet { if tier != oldValue { apply() } } }
    var reduceMotion = false { didSet { if reduceMotion != oldValue { apply() } } }

    private var updateLink: AnyObject?
    private nonisolated(unsafe) var displayLink: CADisplayLink?
    private var lastTick: TimeInterval = 0
    private nonisolated(unsafe) var observers: [NSObjectProtocol] = []

    deinit {
        displayLink?.invalidate()
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
    }

    /// Second-hand steps per second. Pushed by the mouse or the wind it sweeps smoothly (60 steps a second
    /// keeps the paws on the hand); throttled it ticks once a second and the characters rest.
    var beat: Double { effectiveTier == .nightstand ? 1 : 60 }

    /// Characters animate only when the clock is running at full speed.
    var motion: DialMotion {
        if reduceMotion { return .still }
        return effectiveTier == .nightstand ? .still : .live
    }

    var effectiveTier: Tier {
        if tier == .scrubbing { return .scrubbing }
        let thermal = ProcessInfo.processInfo.thermalState
        if reduceMotion || batteryThrottle || ProcessInfo.processInfo.isLowPowerModeEnabled
            || thermal == .serious || thermal == .critical {
            return .nightstand
        }
        return tier
    }

    func attach(to view: UIView) {
        guard updateLink == nil, displayLink == nil else { return }
        if #available(iOS 18.0, *) {
            let link = UIUpdateLink(view: view)
            link.addAction { [weak self] _, info in
                MainActor.assumeIsolated {
                    self?.tick(modelTime: info.modelTime,
                               presentationLead: max(0, info.estimatedPresentationTime - info.modelTime))
                }
            }
            // Enable before requesting continuous updates; setting it on a disabled link traps.
            link.isEnabled = true
            link.requiresContinuousUpdates = true
            self.updateLink = link
        } else {
            let proxy = DisplayLinkProxy { [weak self] link in
                MainActor.assumeIsolated {
                    self?.tick(modelTime: link.timestamp,
                               presentationLead: max(0, link.targetTimestamp - link.timestamp))
                }
            }
            let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.step(_:)))
            link.add(to: .main, forMode: .common)
            self.displayLink = link
        }
        for name in [ProcessInfo.thermalStateDidChangeNotification, Notification.Name.NSProcessInfoPowerStateDidChange] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.apply() }
            })
        }
        apply()
    }

    private func preferredRange(for tier: Tier) -> CAFrameRateRange {
        switch tier {
        case .scrubbing: CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        case .passive: CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)
        case .nightstand: CAFrameRateRange(minimum: 1, maximum: 15, preferred: 10)
        }
    }

    private func apply() {
        let currentTier = effectiveTier
        if #available(iOS 18.0, *), let link = updateLink as? UIUpdateLink {
            guard isActive else {
                // Clear continuous updates before disabling; setting it on a disabled link traps.
                if link.isEnabled {
                    link.requiresContinuousUpdates = false
                    link.isEnabled = false
                }
                lastTick = 0
                objectWillChange.send()
                return
            }
            if !link.isEnabled {
                link.isEnabled = true
            }
            link.requiresContinuousUpdates = true
            link.wantsLowLatencyEventDispatch = currentTier == .scrubbing
            link.preferredFrameRateRange = preferredRange(for: currentTier)
            objectWillChange.send()
            return
        }
        if let link = displayLink {
            guard isActive else {
                link.isPaused = true
                lastTick = 0
                objectWillChange.send()
                return
            }
            link.preferredFrameRateRange = preferredRange(for: currentTier)
            link.isPaused = false
            objectWillChange.send()
        }
    }

    private func tick(modelTime: TimeInterval, presentationLead: TimeInterval) {
        let dt = lastTick == 0 ? 0 : min(0.25, modelTime - lastTick)
        lastTick = modelTime
        // Emit one change per frame for both `now` and `phase`.
        objectWillChange.send()
        now = Date().addingTimeInterval(presentationLead)
        if !reduceMotion { phase += dt }
    }
}

private final class DisplayLinkProxy: NSObject {
    private let handler: (CADisplayLink) -> Void

    init(_ handler: @escaping (CADisplayLink) -> Void) {
        self.handler = handler
    }

    @objc func step(_ link: CADisplayLink) {
        handler(link)
    }
}

/// Hosts a `UIView` so `FrameClock` can bind `UIUpdateLink` or `CADisplayLink` to the scene.
struct FrameClockAnchor: UIViewRepresentable {
    let clock: FrameClock

    func makeUIView(context: Context) -> UIView {
        let v = AnchorView()
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        v.onWindow = { [clock] view in clock.attach(to: view) }
        return v
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    final class AnchorView: UIView {
        var onWindow: ((UIView) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            // SwiftUI inserts this view during a UI update; UIUpdateLink traps if configured then.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.window != nil else { return }
                self.onWindow?(self)
            }
        }
    }
}
