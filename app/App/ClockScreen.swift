import ClockCore
import DialKit
import SwiftUI
import UIKit

/// The full-screen timepiece (spec §6).
struct ClockScreen: View {
    @EnvironmentObject private var model: ClockModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var hSize
    @StateObject private var clock = FrameClock()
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
                .animation(marginAnimation, value: marginVisible)
                .onValueChange(of: canShowMargin, initial: true) { nowSupports in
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
        .hidePersistentSystemOverlays()
        .statusBarHidden(!chromeVisible)
        .sheet(isPresented: $showTelemetry) {
            telemetry(frame, layout: .sheet)
                .telemetrySheetStyle()
        }
        .sheet(isPresented: $showSettings) { SettingsView().environmentObject(model) }
        .onAppear {
            clock.reduceMotion = reduceMotion
            revealChrome()
            model.places.requestLocation()
        }
        .onValueChange(of: scenePhase, initial: true) { newPhase in clock.isActive = (newPhase == .active) }
        .onValueChange(of: reduceMotion, initial: true) { newReduce in clock.reduceMotion = newReduce }
        .onValueChange(of: model.batteryThrottle, initial: true) { throttle in clock.batteryThrottle = throttle }
        .onValueChange(of: model.places.active.locationKey) { _ in
            Task { await model.refreshWeather(isTravelMove: model.places.active.id == nil) }
        }
        .onValueChange(of: model.places.active.id) { _ in
            Task { await model.refreshWeather(isTravelMove: false) }
        }
        .onValueChange(of: clock.now) { now in model.expireScrubIfIdle(now: now) }
        .task {
            while !Task.isCancelled {
                await model.refreshLocationAndWeather(force: false, isTravelMove: true)
                try? await Task.sleep(nanoseconds: 30 * 60 * 1_000_000_000)
            }
        }
        .clockKeyboardShortcuts(enabled: !showTelemetry && !showSettings) { action in handleKeyAction(action) }
    }

    private var marginAnimation: Animation {
        if #available(iOS 17.0, *) {
            return .smooth(duration: 0.35)
        }
        return .spring(response: 0.35, dampingFraction: 1.0)
    }

    private func handleKeyAction(_ action: ClockKeyAction) {
        switch action {
        case .scrubBack: model.scrub(by: -15 * 60)
        case .scrubForward: model.scrub(by: 15 * 60)
        case .almanacBack: model.almanacStep(days: -1)
        case .almanacForward: model.almanacStep(days: 1)
        case .returnLive: model.returnToLive()
        case .toggleTelemetry: toggleTelemetry()
        case .cycleCity: model.places.cycle()
        case .rerollSecond:
            model.rerollSecondHandActor(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        case .pokeMinute:
            model.pokeMinuteMover(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        case .swapResident:
            model.swapHourHandResident(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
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
        let doubleTap = TapGesture(count: 2).onEnded {
            if model.isPreview {
                model.returnToLive()
            } else {
                model.rerollSecondHandActor(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
            }
        }
        let keeperSingleTap = TapGesture(count: 1).onEnded {
            model.pokeKeeper(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        let minuteSingleTap = TapGesture(count: 1).onEnded {
            model.pokeMinuteMover(now: clock.now, ambientPhase: clock.phase, beat: clock.beat, motion: clock.motion)
        }
        let lang = model.settings.language
        let keeperHit = DialRenderer.keeperHitTarget(in: CGSize(width: side, height: side), frame: frame)
        let keeperCenter = CGPoint(x: keeperHit.center.x + (size.width - side) / 2,
                                   y: keeperHit.center.y + (size.height - side) / 2)
        let minuteHit = DialRenderer.minuteTipHitTarget(in: CGSize(width: side, height: side), frame: frame)
        let minuteCenter = CGPoint(x: minuteHit.center.x + (size.width - side) / 2,
                                   y: minuteHit.center.y + (size.height - side) / 2)
        let minuteDiameter = minuteHit.radius * 2
        let liveCompanions = !model.isPreview && model.settings.companionsEnabled && clock.motion == .live
        let hapticTriggers = DialHapticTriggers(
            scrubDetent: Int(model.scrubOffset / 900),
            rerollCount: model.rerollCount,
            keeperTapCount: model.keeperTapCount,
            residentSwapCount: model.residentSwapCount,
            minuteTapCount: model.minuteTapCount,
            sunAboveHorizon: crossedSunEvent(frame)
        )
        return ZStack {
            DialCanvas(frame: frame)
                .frame(width: side, height: side)
                .frame(width: size.width, height: size.height)
                .contentShape(Circle().inset(by: (min(size.width, size.height) - side) / 2))
                .dialCanvasTap(doubleTap: doubleTap) { location in
                    if let location, liveCompanions {
                        let local = CGPoint(x: location.x - (size.width - side) / 2,
                                            y: location.y - (size.height - side) / 2)
                        if hypot(local.x - keeperHit.center.x, local.y - keeperHit.center.y) <= keeperHit.radius {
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

            if liveCompanions {
                // iOS 15 lacks SpatialTapGesture; dedicated Minute-Hand outer-shaft hit target sits below the Keeper zone.
                if #unavailable(iOS 16.0) {
                    Circle()
                        .fill(.clear)
                        .frame(width: minuteDiameter, height: minuteDiameter)
                        .contentShape(Circle())
                        .position(minuteCenter)
                        .gesture(doubleTap.exclusively(before: minuteSingleTap))
                        .accessibilityHidden(true)
                }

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
        // Attach Rehaut scrubbing on the outer ZStack so drags starting over the iOS 15 Minute-Hand zone still scrub.
        .simultaneousGesture(rehautDrag(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: dialR))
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
        .onScrollGesture(enabled: !showTelemetry && !showSettings) { model.scrub(by: $0 * 60) }
        .dialHaptics(hapticTriggers)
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
            try? await Task.sleep(nanoseconds: 4 * 1_000_000_000)
            if !Task.isCancelled { chromeVisible = false }
        }
    }
}

extension View {
    /// Cross-version `onChange(of:)` supporting `initial: true` down to iOS 15 without deprecation warnings.
    @ViewBuilder
    func onValueChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V) -> Void) -> some View {
        if #available(iOS 17.0, *) {
            onChange(of: value, initial: initial) { _, newValue in action(newValue) }
        } else {
            onChange(of: value, perform: action)
                .onAppear {
                    if initial { action(value) }
                }
        }
    }

    @ViewBuilder
    func hidePersistentSystemOverlays() -> some View {
        if #available(iOS 16.0, *) {
            persistentSystemOverlays(.hidden)
        } else {
            self
        }
    }

    @ViewBuilder
    func clockKeyboardShortcuts(enabled: Bool, _ handle: @escaping (ClockKeyAction) -> Void) -> some View {
        if #available(iOS 17.0, *) {
            focusable()
                .onKeyPress(.leftArrow, phases: .down) { key in
                    handle(key.modifiers.contains(.shift) ? .almanacBack : .scrubBack); return .handled
                }
                .onKeyPress(.rightArrow, phases: .down) { key in
                    handle(key.modifiers.contains(.shift) ? .almanacForward : .scrubForward); return .handled
                }
                .onKeyPress(.escape) { handle(.returnLive); return .handled }
                .onKeyPress("0") { handle(.returnLive); return .handled }
                .onKeyPress("t") { handle(.toggleTelemetry); return .handled }
                .onKeyPress("c") { handle(.cycleCity); return .handled }
                .onKeyPress("r") { handle(.rerollSecond); return .handled }
                .onKeyPress("m") { handle(.pokeMinute); return .handled }
                .onKeyPress("k") { handle(.swapResident); return .handled }
        } else {
            background(LegacyKeyboardHost(enabled: enabled, onKey: handle).allowsHitTesting(false))
        }
    }

    @ViewBuilder
    func dialCanvasTap<G: Gesture>(doubleTap: G, onSingleTap: @escaping (CGPoint?) -> Void) -> some View {
        if #available(iOS 16.0, *) {
            gesture(doubleTap.exclusively(before: SpatialTapGesture(count: 1, coordinateSpace: .local).onEnded {
                onSingleTap($0.location)
            }))
        } else {
            gesture(doubleTap.exclusively(before: TapGesture(count: 1).onEnded {
                onSingleTap(nil)
            }))
        }
    }

    @ViewBuilder
    func dialHaptics(_ triggers: DialHapticTriggers) -> some View {
        if #available(iOS 17.0, *) {
            sensoryFeedback(.selection, trigger: triggers.scrubDetent)
                .sensoryFeedback(.selection, trigger: triggers.rerollCount)
                .sensoryFeedback(.impact(weight: .light), trigger: triggers.keeperTapCount)
                .sensoryFeedback(.impact(weight: .medium), trigger: triggers.residentSwapCount)
                .sensoryFeedback(.impact(weight: .light), trigger: triggers.minuteTapCount)
                .sensoryFeedback(.impact(weight: .medium), trigger: triggers.sunAboveHorizon)
        } else {
            onValueChange(of: triggers.scrubDetent) { _ in UISelectionFeedbackGenerator().selectionChanged() }
                .onValueChange(of: triggers.rerollCount) { _ in UISelectionFeedbackGenerator().selectionChanged() }
                .onValueChange(of: triggers.keeperTapCount) { _ in UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                .onValueChange(of: triggers.residentSwapCount) { _ in UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                .onValueChange(of: triggers.minuteTapCount) { _ in UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                .onValueChange(of: triggers.sunAboveHorizon) { _ in UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        }
    }

    @ViewBuilder
    func telemetrySheetStyle() -> some View {
        if #available(iOS 16.4, *) {
            presentationDetents([.medium, .large])
                .presentationBackground(Color(hex: 0x15171C))
        } else if #available(iOS 16.0, *) {
            background(Color(hex: 0x15171C).ignoresSafeArea())
                .presentationDetents([.medium, .large])
        } else {
            background(Color(hex: 0x15171C).ignoresSafeArea())
                .background(LegacySheetDetentsConfigurator().allowsHitTesting(false))
        }
    }

    /// Two-finger trackpad / mouse-wheel scroll (iPad), delta in minutes per point.
    @ViewBuilder
    func onScrollGesture(enabled: Bool = true, _ action: @escaping (Double) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            gesture(ScrollWheelGesture(action: action))
        } else {
            background(LegacyScrollBridge(enabled: enabled, action: action).allowsHitTesting(false))
        }
    }
}

/// Trackpad scroll as a gesture via `UIPanGestureRecognizer` with discrete scroll types (iOS 18+).
@available(iOS 18.0, *)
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

/// Hardware keyboard actions handled via `onKeyPress` (iOS 17+) or `UIKeyCommand` (iOS 15-16).
enum ClockKeyAction {
    case scrubBack, scrubForward, almanacBack, almanacForward, returnLive, toggleTelemetry, cycleCity
    case rerollSecond, pokeMinute, swapResident
}

/// Bundled haptic feedback triggers for the dial.
struct DialHapticTriggers: Equatable {
    let scrubDetent: Int
    let rerollCount: Int
    let keeperTapCount: Int
    let residentSwapCount: Int
    let minuteTapCount: Int
    let sunAboveHorizon: Bool
}

/// Captures hardware keyboard shortcuts via `UIKeyCommand` on iOS 15-16, retrying first responder after sheet dismissal.
private struct LegacyKeyboardHost: UIViewControllerRepresentable {
    let enabled: Bool
    let onKey: (ClockKeyAction) -> Void

    func makeUIViewController(context: Context) -> KeyboardHostController {
        let vc = KeyboardHostController()
        vc.acceptsKeyCommands = enabled
        vc.onKey = onKey
        return vc
    }

    func updateUIViewController(_ uiViewController: KeyboardHostController, context: Context) {
        uiViewController.acceptsKeyCommands = enabled
        uiViewController.onKey = onKey
        uiViewController.syncFirstResponder()
    }

    final class KeyboardHostController: UIViewController {
        var acceptsKeyCommands = true
        var onKey: ((ClockKeyAction) -> Void)?

        override var canBecomeFirstResponder: Bool { acceptsKeyCommands }

        override var keyCommands: [UIKeyCommand]? {
            guard acceptsKeyCommands else { return nil }
            let items: [(String, UIKeyModifierFlags, Selector)] = [
                (UIKeyCommand.inputLeftArrow, [], #selector(handleScrubBack)),
                (UIKeyCommand.inputRightArrow, [], #selector(handleScrubForward)),
                (UIKeyCommand.inputLeftArrow, .shift, #selector(handleAlmanacBack)),
                (UIKeyCommand.inputRightArrow, .shift, #selector(handleAlmanacForward)),
                (UIKeyCommand.inputEscape, [], #selector(handleReturnLive)),
                ("0", [], #selector(handleReturnLive)),
                ("t", [], #selector(handleToggleTelemetry)),
                ("c", [], #selector(handleCycleCity)),
                ("r", [], #selector(handleRerollSecond)),
                ("m", [], #selector(handlePokeMinute)),
                ("k", [], #selector(handleSwapResident)),
            ]
            return items.map { input, flags, sel in
                let cmd = UIKeyCommand(input: input, modifierFlags: flags, action: sel)
                cmd.wantsPriorityOverSystemBehavior = true
                return cmd
            }
        }

        override func loadView() {
            let v = UIView()
            v.isUserInteractionEnabled = false
            v.backgroundColor = .clear
            view = v
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            syncFirstResponder()
        }

        func syncFirstResponder() {
            guard let window = view.window else { return }
            if acceptsKeyCommands {
                if isFirstResponder { return }
                if becomeFirstResponder() { return }
                // A dismissing modal sheet may still hold responder status during its transition; retry once finished.
                let root = window.rootViewController
                if let coordinator = root?.presentedViewController?.transitionCoordinator ?? root?.transitionCoordinator {
                    coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                        self?.syncFirstResponder()
                    }
                } else if root?.presentedViewController != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                        self?.syncFirstResponder()
                    }
                }
            } else if isFirstResponder {
                resignFirstResponder()
            }
        }

        @objc private func handleScrubBack() { onKey?(.scrubBack) }
        @objc private func handleScrubForward() { onKey?(.scrubForward) }
        @objc private func handleAlmanacBack() { onKey?(.almanacBack) }
        @objc private func handleAlmanacForward() { onKey?(.almanacForward) }
        @objc private func handleReturnLive() { onKey?(.returnLive) }
        @objc private func handleToggleTelemetry() { onKey?(.toggleTelemetry) }
        @objc private func handleCycleCity() { onKey?(.cycleCity) }
        @objc private func handleRerollSecond() { onKey?(.rerollSecond) }
        @objc private func handlePokeMinute() { onKey?(.pokeMinute) }
        @objc private func handleSwapResident() { onKey?(.swapResident) }
    }
}

/// Attaches a scroll-only `UIPanGestureRecognizer` scoped to the dial bounds on iOS 15-17 without intercepting touches.
private struct LegacyScrollBridge: UIViewRepresentable {
    let enabled: Bool
    let action: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    func makeUIView(context: Context) -> WindowObserverView {
        let v = WindowObserverView()
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        context.coordinator.hostView = v
        v.onWindowChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        return v
    }

    func updateUIView(_ uiView: WindowObserverView, context: Context) {
        context.coordinator.hostView = uiView
        context.coordinator.action = action
        context.coordinator.setEnabled(enabled)
        context.coordinator.attach(to: uiView.window)
    }

    static func dismantleUIView(_ uiView: WindowObserverView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class WindowObserverView: UIView {
        var onWindowChange: ((UIWindow?) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            onWindowChange?(window)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var action: (Double) -> Void
        weak var hostView: UIView?
        private lazy var recognizer: UIPanGestureRecognizer = {
            let g = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            g.allowedScrollTypesMask = .all
            g.allowedTouchTypes = []
            g.cancelsTouchesInView = false
            g.delegate = self
            return g
        }()
        private weak var attachedWindow: UIWindow?

        init(action: @escaping (Double) -> Void) { self.action = action }

        func setEnabled(_ enabled: Bool) {
            recognizer.isEnabled = enabled
        }

        func attach(to window: UIWindow?) {
            guard attachedWindow !== window else { return }
            detach()
            guard let window else { return }
            window.addGestureRecognizer(recognizer)
            attachedWindow = window
        }

        func detach() {
            if let attachedWindow {
                attachedWindow.removeGestureRecognizer(recognizer)
                self.attachedWindow = nil
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let hostView else { return false }
            return hostView.bounds.contains(gestureRecognizer.location(in: hostView))
        }

        @objc private func handlePan(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            g.setTranslation(.zero, in: g.view)
            action(Double(-t.y + t.x))
        }
    }
}

/// Configures medium and large sheet detents once via `UISheetPresentationController` on iOS 15.
private struct LegacySheetDetentsConfigurator: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> DetentHostController { DetentHostController() }
    func updateUIViewController(_ uiViewController: DetentHostController, context: Context) {
        uiViewController.applyDetentsIfNeeded()
    }

    final class DetentHostController: UIViewController {
        private var didConfigure = false

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            applyDetentsIfNeeded()
        }

        func applyDetentsIfNeeded() {
            guard !didConfigure,
                  let sheet = parent?.sheetPresentationController ?? sheetPresentationController else { return }
            didConfigure = true
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
    }
}
