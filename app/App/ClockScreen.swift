import ClockCore
import DialKit
import SwiftUI
import UIKit

/// The full-screen timepiece (spec §6).
struct ClockScreen: View {
    @Environment(ClockModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var hSize
    @State private var clock = FrameClock()
    @State private var chromeVisible = true
    @State private var chromeHideTask: Task<Void, Never>?
    @State private var showTelemetry = false
    @State private var showSettings = false
    @State private var marginVisible = false
    @State private var supportsMargin = false
    @State private var dragAngle: Double?

    var body: some View {
        let frame = model.frame(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        let theme = DialTheme(altitude: frame.sky.sunAltitude, rising: frame.sky.sunRising, cooling: 0,
                              alwaysDark: model.settings.alwaysDark)

        ZStack {
            // Layer 1: Full-bleed physically centered dial (ignores safe area so Dynamic Island & Home Indicator
            // never shift the circular dial off dead-center in either portrait or landscape).
            GeometryReader { geo in
                let canShowMargin = Layout.marginSlot(size: geo.size, regular: hSize == .regular) != nil
                let layout = Layout(size: geo.size, regular: hSize == .regular, marginVisible: marginVisible)
                ZStack {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { revealChrome() }
                    switch layout {
                    case .landscapeMargin:
                        // iPad landscape: dial on the left, telemetry column on the right.
                        HStack(spacing: 0) {
                            dial(frame, size: CGSize(width: geo.size.width * 0.60, height: geo.size.height))
                        telemetry(frame, layout: .column)
                            .frame(width: geo.size.width * 0.36)
                            .padding(.top, 56)
                            .padding(.bottom, 28)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                            Spacer(minLength: 0)
                        }
                    case .portraitMargin:
                        // iPad portrait: dial on top, three telemetry cards side by side below.
                        VStack(spacing: 0) {
                            dial(frame, size: CGSize(width: geo.size.width, height: geo.size.height * 0.66))
                            telemetry(frame, layout: .row)
                                .padding(.horizontal, 28)
                                .padding(.bottom, 24)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    case .dialOnly:
                        dial(frame, size: geo.size)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .animation(.smooth(duration: 0.35), value: marginVisible)
                .onChange(of: canShowMargin, initial: true) { _, nowSupports in
                    supportsMargin = nowSupports
                    if nowSupports && showTelemetry {
                        showTelemetry = false
                        marginVisible = true
                    }
                }
            }
            .ignoresSafeArea()

            // Layer 2: Safe-area-respecting chrome and bottom bar (automatically clears Dynamic Island,
            // notch, rounded corners, and Home Indicator in both portrait and landscape).
            GeometryReader { safeGeo in
                let layout = Layout(size: safeGeo.size, regular: hSize == .regular, marginVisible: marginVisible)
                let wideChrome = safeGeo.size.width >= 560
                let compactLandscape = safeGeo.size.width > safeGeo.size.height && safeGeo.size.height < 520
                VStack {
                    chrome(frame, layout: layout, wideChrome: wideChrome, compactLandscape: compactLandscape)
                    Spacer()
                    if model.isPreview {
                        returnPill
                            .padding(.bottom, compactLandscape ? 8 : 16)
                    } else if !wideChrome && model.pass.isActive && model.snapshot != nil && layout == .dialOnly {
                        openMeteoAttribution
                            .opacity(chromeVisible ? 1 : 0)
                            .allowsHitTesting(chromeVisible)
                            .accessibilityHidden(!chromeVisible)
                            .animation(.easeInOut(duration: 0.4), value: chromeVisible)
                            .padding(.bottom, 12)
                    }
                }
                .frame(width: safeGeo.size.width, height: safeGeo.size.height)
            }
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
        .onChange(of: scenePhase, initial: true) { clock.isActive = (scenePhase == .active) }
        .onChange(of: reduceMotion, initial: true) { clock.reduceMotion = reduceMotion }
        .onChange(of: model.batteryThrottle, initial: true) { clock.batteryThrottle = model.batteryThrottle }
        .onChange(of: model.places.active.locationKey) {
            Task { await model.refreshWeather(isTravelMove: model.places.active.id == nil) }
        }
        .onChange(of: model.places.active.id) {
            Task { await model.refreshWeather(isTravelMove: false) }
        }
        .onChange(of: clock.now) { model.expireScrubIfIdle(now: clock.now) }
        .task {
            while !Task.isCancelled {
                await model.refreshLocationAndWeather(force: false, isTravelMove: true)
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
        .onKeyPress("t") { toggleTelemetry(); return .handled }
        .onKeyPress("c") { model.places.cycle(); return .handled }
        .onKeyPress("r") {
            model.rerollSecondHandActor(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
            return .handled
        }
        .onKeyPress("m") {
            model.pokeMinuteMover(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
            return .handled
        }
        .onKeyPress("k") {
            model.swapHourHandResident(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
            return .handled
        }
    }

    /// How the screen is split (spec §6.3). Every launch starts dial-only; wide iPad layouts toggle a margin, others a sheet.
    enum Layout: Equatable {
        case landscapeMargin, portraitMargin, dialOnly

        static func marginSlot(size: CGSize, regular: Bool) -> Layout? {
            guard regular else { return nil }
            if size.width > size.height * 1.15 && size.height >= 520 {
                return .landscapeMargin
            } else if size.height > size.width * 1.15 && size.width >= 700 {
                return .portraitMargin
            } else {
                // iPhone landscape (even Plus/Pro Max with regular hSize) and compact Split View windows: centered dial + sheet.
                return nil
            }
        }

        init(size: CGSize, regular: Bool, marginVisible: Bool) {
            if marginVisible, let slot = Self.marginSlot(size: size, regular: regular) {
                self = slot
            } else {
                self = .dialOnly
            }
        }
    }

    private func toggleTelemetry() {
        revealChrome()
        if supportsMargin {
            showTelemetry = false
            withAnimation { marginVisible.toggle() }
        } else {
            showTelemetry.toggle()
        }
    }

    private func telemetry(_ frame: DialFrame, layout: TelemetryPanel.Layout) -> some View {
        // Rounded to the minute so the panel's searches don't rerun every frame.
        let minute = Date(timeIntervalSince1970: (frame.date.timeIntervalSince1970 / 60).rounded(.down) * 60)
        return TelemetryPanel(date: minute, place: model.places.active, language: model.settings.language,
                              boundary: model.settings.zodiacBoundary,
                              snapshot: model.pass.isActive ? model.snapshot : nil,
                              archive: model.pass.isActive ? model.archive : nil,
                              passActive: model.pass.isActive,
                              activeLivingHand: model.settings.handForm == .ambient ? frame.livingHand : nil,
                              activeAutoHandStyle: model.settings.handStyle == .auto ? frame.handStyle : nil,
                              activeResident: HourHandResident.resolve(for: frame),
                              activeActor: SecondHandCast.resolve(for: frame)?.actor,
                              activeMinuteMover: model.settings.companionsEnabled
                                  ? (MinuteMoverDirector.resolve(for: frame)?.mover
                                      ?? MinuteMoverDirector.mover(
                                          forEpochMinute: Int(floor(frame.date.timeIntervalSince1970 / 60)) + 1,
                                          frame: frame))
                                  : nil,
                              layout: layout,
                              onRefresh: { Task { await model.refreshLocationAndWeather(force: true) } })
            .equatable()
    }

    // MARK: Dial and gestures

    private func dial(_ frame: DialFrame, size: CGSize) -> some View {
        let side = min(size.width, size.height) * 0.99
        let dialR = DialRenderer.dialRadius(in: CGSize(width: side, height: side), surface: .app)
        let doubleTap = SpatialTapGesture(count: 2, coordinateSpace: .local).onEnded { _ in
            if model.isPreview {
                model.returnToLive()
            } else {
                model.rerollSecondHandActor(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
            }
        }
        let singleTap = SpatialTapGesture(count: 1, coordinateSpace: .local).onEnded { value in
            let location = value.location
            if !model.isPreview, model.settings.companionsEnabled, clock.motion == .live {
                let local = CGPoint(x: location.x - (size.width - side) / 2,
                                    y: location.y - (size.height - side) / 2)
                let hit = DialRenderer.keeperHitTarget(in: CGSize(width: side, height: side), frame: frame)
                if hypot(local.x - hit.center.x, local.y - hit.center.y) <= hit.radius {
                    model.pokeKeeper(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
                    return
                }
                if DialRenderer.isInsideMinuteTipHitTarget(local, in: CGSize(width: side, height: side), frame: frame) {
                    model.pokeMinuteMover(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
                    return
                }
            }
            revealChrome()
        }
        let keeperSingleTap = TapGesture(count: 1).onEnded {
            model.pokeKeeper(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        let lang = model.settings.language
        let keeperHit = DialRenderer.keeperHitTarget(in: CGSize(width: side, height: side), frame: frame)
        let keeperCenter = CGPoint(x: keeperHit.center.x + (size.width - side) / 2,
                                   y: keeperHit.center.y + (size.height - side) / 2)
        return ZStack {
            DialCanvas(frame: frame)
                .frame(width: side, height: side)
                .frame(width: size.width, height: size.height)
                .contentShape(Circle().inset(by: (min(size.width, size.height) - side) / 2))
                .gesture(rehautDrag(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: dialR))
                .gesture(doubleTap.exclusively(before: singleTap))

            if !model.isPreview, model.settings.companionsEnabled, clock.motion == .live {
                // Dedicated Carriage hit zone supporting single-tap (vignette), double-tap (second hand), and 0.45 s long-press (swap resident).
                Circle()
                    .fill(.clear)
                    .frame(width: keeperHit.radius * 2, height: keeperHit.radius * 2)
                    .contentShape(Circle())
                    .position(keeperCenter)
                    .gesture(doubleTap.exclusively(before: keeperSingleTap))
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                            model.swapHourHandResident(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
                        }
                    )
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityAction(named: actionLabel(.pokeKeeper, lang)) {
            model.pokeKeeper(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        .accessibilityAction(named: actionLabel(.swapResident, lang)) {
            model.swapHourHandResident(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        .accessibilityAction(named: actionLabel(.pokeMinute, lang)) {
            model.pokeMinuteMover(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        .accessibilityAction(named: actionLabel(.rerollSecond, lang)) {
            model.rerollSecondHandActor(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        .onScrollGesture { model.scrub(by: $0 * 60) }
        .sensoryFeedback(.selection, trigger: Int(model.scrubOffset / 900))
        .sensoryFeedback(.selection, trigger: model.rerollCount)
        .sensoryFeedback(.impact(weight: .light), trigger: model.keeperTapCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: model.residentSwapCount)
        .sensoryFeedback(.impact(weight: .light), trigger: model.minuteTapCount)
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
    private func chrome(_ frame: DialFrame, layout: Layout, wideChrome: Bool, compactLandscape: Bool) -> some View {
        let isOpen = supportsMargin ? marginVisible : showTelemetry
        let icon = supportsMargin ? "sidebar.trailing" : (isOpen ? "info.circle.fill" : "info.circle")
        let lang = model.settings.language
        let fallbackPlace = currentLocationLabel(lang)
        return HStack(alignment: .center, spacing: 12) {
            Menu {
                ForEach(model.places.all, id: \.self) { p in
                    Button(p.id == nil ? "\(p.name.isEmpty ? fallbackPlace : p.name) ⌖" : p.name) { model.places.select(p) }
                }
            } label: {
                Label(model.places.active.name.isEmpty ? fallbackPlace : model.places.active.name,
                      systemImage: model.places.active.id == nil ? "location.fill" : "mappin")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if wideChrome && !compactLandscape && model.pass.isActive && model.snapshot != nil && layout == .dialOnly {
                openMeteoAttribution
                Spacer(minLength: 8)
            }
            Button { toggleTelemetry() } label: {
                Label(detailsLabel(lang), systemImage: icon)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.white.opacity(isOpen ? 0.22 : 0.10)))
            }
            .accessibilityLabel(detailsAccessibilityLabel(open: isOpen, language: lang))
            Button {
                revealChrome()
                showSettings = true
            } label: { Image(systemName: "gearshape") }
                .accessibilityLabel(settingsLabel(lang))
        }
        .font(.title3)
        .padding(.horizontal, compactLandscape ? 16 : 20)
        .padding(.top, compactLandscape ? 8 : 10)
        .foregroundStyle(.white.opacity(0.85))
        .opacity(chromeVisible ? 1 : 0)
        .allowsHitTesting(chromeVisible)
        .accessibilityHidden(!chromeVisible)
        .animation(.easeInOut(duration: 0.4), value: chromeVisible)
    }

    private var openMeteoAttribution: some View {
        Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!)
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.5))
    }

    private func detailsLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Details"
        case .simplifiedChinese: "详情"
        case .traditionalChinese: "詳情"
        }
    }

    private func detailsAccessibilityLabel(open: Bool, language: DialLanguage) -> String {
        switch (open, language) {
        case (true, .english): "Hide details"
        case (true, .simplifiedChinese): "隐藏详情"
        case (true, .traditionalChinese): "隱藏詳情"
        case (false, .english): "Show details"
        case (false, .simplifiedChinese): "显示详情"
        case (false, .traditionalChinese): "顯示詳情"
        }
    }

    private enum DialAccessibilityAction { case pokeKeeper, swapResident, pokeMinute, rerollSecond }

    private func actionLabel(_ action: DialAccessibilityAction, _ language: DialLanguage) -> String {
        switch (action, language) {
        case (.pokeKeeper, .english): "Interact with Temperature Keeper"
        case (.pokeKeeper, .simplifiedChinese): "轻点温守小人"
        case (.pokeKeeper, .traditionalChinese): "輕點溫守小人"
        case (.swapResident, .english): "Swap Hour-Hand Resident"
        case (.swapResident, .simplifiedChinese): "切换时针常驻居民"
        case (.swapResident, .traditionalChinese): "切換時針常駐居民"
        case (.pokeMinute, .english): "Preview Minute-Hand Mover"
        case (.pokeMinute, .simplifiedChinese): "预览分针推手"
        case (.pokeMinute, .traditionalChinese): "預覽分針推手"
        case (.rerollSecond, .english): "Switch Second-Hand Actor"
        case (.rerollSecond, .simplifiedChinese): "切换秒针主角"
        case (.rerollSecond, .traditionalChinese): "切換秒針主角"
        }
    }

    private func currentLocationLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Current Location"
        case .simplifiedChinese: "当前位置"
        case .traditionalChinese: "目前位置"
        }
    }

    private func settingsLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Settings"
        case .simplifiedChinese: "设置"
        case .traditionalChinese: "設定"
        }
    }

    private func returnToLiveLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Return to Live"
        case .simplifiedChinese: "返回实时"
        case .traditionalChinese: "返回即時"
        }
    }

    private var returnPill: some View {
        let title = returnToLiveLabel(model.settings.language)
        return Button { model.returnToLive() } label: {
            Text("\(offsetLabel) · \(title)")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .padding(.horizontal, 16).padding(.vertical, 9)
                .background(Capsule().fill(DialTheme.vermilion))
                .foregroundStyle(.white)
        }
        .accessibilityLabel(title)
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
