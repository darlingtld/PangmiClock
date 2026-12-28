import ClockCore
import DialKit
import SwiftUI
import UIKit

/// The full-screen timepiece (spec §6).
struct ClockScreen: View {
    @Environment(ClockModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var hSize
    @State private var clock = FrameClock()
    @State private var chromeVisible = true
    @State private var chromeHideTask: Task<Void, Never>?
    @State private var showTelemetry = false
    @State private var showSettings = false
    @State private var marginVisible = true
    @State private var dragAngle: Double?

    var body: some View {
        let frame = model.frame(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        let theme = DialTheme(altitude: frame.sky.sunAltitude, rising: frame.sky.sunRising, cooling: 0,
                              alwaysDark: model.settings.alwaysDark)

        GeometryReader { geo in
            let layout = Layout(size: geo.size, regular: hSize == .regular, marginVisible: marginVisible)
            ZStack {
                switch layout {
                case .landscapeMargin:
                    // iPad landscape: dial on the left, telemetry column on the right.
                    HStack(spacing: 0) {
                        dial(frame, size: CGSize(width: geo.size.width * 0.60, height: geo.size.height), marginShown: true)
                        telemetry(frame, layout: .column)
                            .frame(width: geo.size.width * 0.36)
                            .padding(.vertical, 64)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        Spacer(minLength: 0)
                    }
                case .portraitMargin:
                    // iPad portrait: dial on top, three telemetry cards side by side below.
                    VStack(spacing: 0) {
                        dial(frame, size: CGSize(width: geo.size.width, height: geo.size.height * 0.66), marginShown: true)
                        telemetry(frame, layout: .row)
                            .padding(.horizontal, 28)
                            .padding(.bottom, 20)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                case .dialOnly:
                    dial(frame, size: geo.size, marginShown: false)
                }
            }
            .overlay(alignment: .top) { chrome(frame, layout: layout) }
            .overlay(alignment: .bottom) { if model.isPreview { returnPill } }
            .animation(.smooth(duration: 0.35), value: marginVisible)
        }
        .background(theme.surround.ignoresSafeArea())
        .background(FrameClockAnchor(clock: clock).allowsHitTesting(false))
        .persistentSystemOverlays(.hidden)
        .statusBarHidden(!chromeVisible)
        .sheet(isPresented: $showTelemetry) {
            telemetry(frame, layout: .sheet)
                .presentationDetents([.medium, .large])
                .presentationBackground(Color(hex: 0x15171C))
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onAppear {
            clock.reduceMotion = reduceMotion
            revealChrome()
            model.places.requestLocation()
        }
        .onChange(of: reduceMotion) { clock.reduceMotion = reduceMotion }
        .onChange(of: model.batteryThrottle, initial: true) { clock.batteryThrottle = model.batteryThrottle }
        .onChange(of: model.places.active) { Task { await model.refreshWeather() } }
        .onChange(of: clock.now) { model.expireScrubIfIdle(now: clock.now) }
        .task {
            while !Task.isCancelled {
                await model.refreshWeather()
                try? await Task.sleep(for: .seconds(30 * 60))
            }
        }
        .focusable()
        .onKeyPress(.leftArrow, phases: .down) { key in
            key.modifiers.contains(.shift) ? model.almanacStep(days: -1) : model.scrub(by: -15 * 60); return .handled
        }
        .onKeyPress(.rightArrow, phases: .down) { key in
            key.modifiers.contains(.shift) ? model.almanacStep(days: 1) : model.scrub(by: 15 * 60); return .handled
        }
        .onKeyPress(.escape) { model.returnToLive(); return .handled }
        .onKeyPress("0") { model.returnToLive(); return .handled }
        .onKeyPress("t") { withAnimation { marginVisible.toggle() }; return .handled }
        .onKeyPress("c") { model.places.cycle(); return .handled }
    }

    /// How the screen is split (spec §6.3). iPad shows telemetry beside or below the dial; iPhone uses a sheet.
    enum Layout: Equatable {
        case landscapeMargin, portraitMargin, dialOnly

        init(size: CGSize, regular: Bool, marginVisible: Bool) {
            guard regular, marginVisible else { self = .dialOnly; return }
            if size.width > size.height * 1.15 {
                self = .landscapeMargin
            } else if size.height > size.width * 1.15 && size.width >= 700 {
                self = .portraitMargin
            } else {
                // Split View or Stage Manager windows near square: dial alone, telemetry on tap.
                self = .dialOnly
            }
        }
    }

    private func telemetry(_ frame: DialFrame, layout: TelemetryPanel.Layout) -> some View {
        // Rounded to the minute so the panel's searches don't rerun every frame.
        let minute = Date(timeIntervalSince1970: (frame.date.timeIntervalSince1970 / 60).rounded(.down) * 60)
        return TelemetryPanel(date: minute, place: model.places.active, language: model.settings.language,
                              boundary: model.settings.zodiacBoundary,
                              snapshot: model.pass.isActive ? model.snapshot : nil,
                              archive: model.pass.isActive ? model.archive : nil,
                              passActive: model.pass.isActive, layout: layout)
            .equatable()
    }

    // MARK: Dial and gestures

    private func dial(_ frame: DialFrame, size: CGSize, marginShown: Bool) -> some View {
        let side = min(size.width, size.height) * 0.92
        return DialCanvas(frame: frame)
            .frame(width: side, height: side)
            .frame(width: size.width, height: size.height)
            .contentShape(Circle().inset(by: (min(size.width, size.height) - side) / 2))
            .gesture(rehautDrag(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: side / 2))
            .onTapGesture(count: 2) { model.returnToLive() }
            .onTapGesture { location in
                revealChrome()
                let d = hypot(location.x - size.width / 2, location.y - size.height / 2) / (side / 2)
                if d < 0.85 && !marginShown { showTelemetry = true }
            }
            .gesture(DragGesture(minimumDistance: 40).onEnded { v in
                if v.translation.height < -60 && abs(v.translation.width) < 80 { showTelemetry = true }
            })
            .onScrollGesture { model.scrub(by: $0 * 60) }
            .sensoryFeedback(.selection, trigger: Int(model.scrubOffset / 900))
            .sensoryFeedback(.impact(weight: .medium), trigger: crossedSunEvent(frame))
    }

    /// Circular drag on the Rehaut: one revolution = 12 hours (spec §6.2).
    private func rehautDrag(center: CGPoint, radius: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                let start = hypot(v.startLocation.x - center.x, v.startLocation.y - center.y) / radius
                guard start >= 0.45 else { return }
                clock.tier = .scrubbing
                let a = atan2(v.location.y - center.y, v.location.x - center.x)
                if let last = dragAngle {
                    var d = a - last
                    if d > .pi { d -= 2 * .pi }
                    if d < -.pi { d += 2 * .pi }
                    model.scrub(by: d / (2 * .pi) * 12 * 3600)
                }
                dragAngle = a
            }
            .onEnded { _ in
                dragAngle = nil
                clock.tier = .passive
            }
    }

    /// Changes value as the Sun crosses the horizon, for a firmer haptic notch.
    private func crossedSunEvent(_ f: DialFrame) -> Bool { f.sky.sunAltitude > -0.833 }

    // MARK: Chrome (fades after 4 s, spec §6.1)

    /// The chrome sits on the dark surround at every hour, so it is always light.
    private func chrome(_ frame: DialFrame, layout: Layout) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Menu {
                ForEach(model.places.all, id: \.self) { p in
                    Button(p.id == nil ? "\(p.name.isEmpty ? "Current Location" : p.name) ⌖" : p.name) { model.places.select(p) }
                }
            } label: {
                Label(model.places.active.name.isEmpty ? "Current Location" : model.places.active.name,
                      systemImage: model.places.active.id == nil ? "location.fill" : "mappin")
                    .font(.subheadline.weight(.medium))
            }
            Spacer()
            if model.pass.isActive && model.snapshot != nil && layout == .dialOnly {
                Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
                    .font(.caption2)
                    .opacity(0.6)
            }
            Spacer()
            if hSize == .regular {
                Button { withAnimation { marginVisible.toggle() } } label: {
                    Image(systemName: marginVisible ? "sidebar.trailing" : "circle.dashed")
                }
                .accessibilityLabel(marginVisible ? "Hide details" : "Show details")
            }
            Button { showSettings = true } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("Settings")
        }
        .font(.title3)
        .padding(.horizontal, 28)
        .padding(.top, 14)
        .foregroundStyle(.white.opacity(0.85))
        .opacity(chromeVisible ? 1 : 0)
        .animation(.easeInOut(duration: 0.4), value: chromeVisible)
    }

    private var returnPill: some View {
        Button { model.returnToLive() } label: {
            Text("\(offsetLabel) · Return to Live")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule().fill(DialTheme.vermilion))
                .foregroundStyle(.white)
        }
        .padding(.bottom, 24)
    }

    private var offsetLabel: String {
        let total = Int(model.scrubOffset / 60)
        let sign = total < 0 ? "−" : "+"
        let m = abs(total)
        if m >= 2 * 24 * 60 { return "\(sign)\(m / 1440)d" }
        return "\(sign)\(m / 60)h \(m % 60)m"
    }

    private func revealChrome() {
        chromeVisible = true
        chromeHideTask?.cancel()
        chromeHideTask = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { chromeVisible = false }
        }
    }
}

extension View {
    /// Two-finger trackpad / mouse-wheel scroll (iPad), delta in minutes per point.
    func onScrollGesture(_ action: @escaping (Double) -> Void) -> some View {
        gesture(ScrollWheelGesture(action: action))
    }
}

/// Trackpad scroll as a gesture via `UIPanGestureRecognizer` with discrete scroll types.
struct ScrollWheelGesture: UIGestureRecognizerRepresentable {
    let action: (Double) -> Void

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer()
        g.allowedScrollTypesMask = .all
        g.allowedTouchTypes = []
        return g
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let t = recognizer.translation(in: recognizer.view)
        recognizer.setTranslation(.zero, in: recognizer.view)
        action(Double(-t.y + t.x))
    }
}
