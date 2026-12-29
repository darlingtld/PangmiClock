import ClockCore
import DialKit
import SwiftUI

/// Full-screen Watch Dial surface (`DialSurface.watch`, spec §8a.1):
/// pure-black edge-to-edge canvas, Always-On monochrome (`isLuminanceReduced`),
/// Digital Crown 1-hour / 1-day detent scrubbing, watchOS 11 Double Tap, and long-press Watch Settings.
struct WatchDialView: View {
    @Environment(WatchClockModel.self) private var model
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            Color.black.ignoresSafeArea()

            timelineContent
                .ignoresSafeArea()
                .focusable(true)
                .digitalCrownRotation(
                    detent: $model.crownDetent,
                    from: model.crownRange.lowerBound,
                    through: model.crownRange.upperBound,
                    by: 1.0,
                    sensitivity: .medium,
                    isContinuous: false,
                    isHapticFeedbackEnabled: true,
                    onChange: { _ in model.isCrownActive = true },
                    onIdle: { model.isCrownActive = false }
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    if model.isPreview {
                        model.resetScrub()
                    } else {
                        model.pokeKeeper()
                    }
                }
                .onLongPressGesture(minimumDuration: 0.5) {
                    model.showingSettings = true
                }

            // WatchOS 11 Double Tap primary action (zero-chrome invisible control; spec §8a.1).
            Button {
                if model.isPreview {
                    model.resetScrub()
                } else {
                    model.pokeKeeper()
                }
            } label: {
                EmptyView()
            }
            .buttonStyle(.plain)
            .handGestureShortcut(.primaryAction)
            .accessibilityHidden(true)

            if model.isPreview && !isLuminanceReduced {
                VStack {
                    scrubPill
                        .padding(.top, 2)
                    Spacer()
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $model.showingSettings) {
            WatchSettingsView()
                .environment(model)
        }
    }

    @ViewBuilder
    private var timelineContent: some View {
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if isLuminanceReduced {
            TimelineView(.everyMinute) { ctx in
                dialView(at: ctx.date, cadenceAllowsSeconds: ctx.cadence == .seconds)
            }
        } else if lowPower || reduceMotion {
            TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                dialView(at: ctx.date, cadenceAllowsSeconds: true)
            }
        } else {
            let interval = model.isCrownActive ? (1.0 / 60.0) : (1.0 / 30.0)
            TimelineView(.animation(minimumInterval: interval)) { ctx in
                dialView(at: ctx.date, cadenceAllowsSeconds: true)
            }
        }
    }

    private func dialView(at date: Date, cadenceAllowsSeconds: Bool) -> some View {
        let frame = model.makeFrame(
            at: date,
            isLuminanceReduced: isLuminanceReduced,
            cadenceAllowsSeconds: cadenceAllowsSeconds,
            reduceMotion: reduceMotion
        )
        return DialCanvas(frame: frame)
            .padding(2)
    }

    private var scrubPill: some View {
        let now = Date()
        let display = model.displayDate(from: now)
        let steps = Int(model.crownDetent.rounded())
        let sign = steps > 0 ? "+" : ""
        let label: String = switch model.scrubMode {
        case .forecast:
            forecastLabel(sign: sign, steps: steps, display: display)
        case .almanac:
            almanacLabel(sign: sign, steps: steps, display: display)
        }
        return HStack(spacing: 6) {
            Button {
                model.resetScrub()
            } label: {
                Text(label)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color(red: 0.96, green: 0.90, blue: 0.75))
                    .lineLimit(1)
            }
            .buttonStyle(.plain)

            Button {
                model.toggleScrubMode()
            } label: {
                Image(systemName: model.scrubMode == .forecast ? "calendar" : "clock")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(red: 0.77, green: 0.63, blue: 0.35))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(Color(red: 0.09, green: 0.12, blue: 0.17, opacity: 0.92))
                .overlay(Capsule().stroke(Color(red: 0.77, green: 0.63, blue: 0.35, opacity: 0.75), lineWidth: 1))
        )
    }

    private func forecastLabel(sign: String, steps: Int, display: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = model.activeTimeZone
        let h = cal.component(.hour, from: display)
        let m = cal.component(.minute, from: display)
        let hm = String(format: "%02d:%02d", h, m)
        if let reading = WeatherReading.resolve(forecast: model.snapshot, archive: nil, at: display) {
            return "\(sign)\(steps)h · \(hm) · \(Int(reading.apparentTemperature.rounded()))°"
        }
        return "\(sign)\(steps)h · \(hm)"
    }

    private func almanacLabel(sign: String, steps: Int, display: Date) -> String {
        if let p = DialPrinting.make(for: display, timeZone: model.activeTimeZone,
                                     language: model.language, strictBeijingTime: model.settings.strictBeijingTime) {
            let lunar = p.solarTerm ?? (p.leapPrefix + p.lunar)
            return "\(sign)\(steps)d · \(lunar)"
        }
        return "\(sign)\(steps)d"
    }
}
