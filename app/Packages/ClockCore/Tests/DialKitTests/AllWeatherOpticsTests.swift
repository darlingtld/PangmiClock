import ClockCore
@testable import DialKit
import SwiftUI
import Testing

@Suite("All-Weather Optics")
struct AllWeatherOpticsTests {
    @Test("DialTheme cooling extends into golden hour, civil twilight, snow, and blizzard")
    func fullAltitudeAndSnowCooling() {
        #expect(DialTheme.cooling(for: .snow) == 0.16)
        let blizzardAtm = AtmosphericProfile(
            precipitation: .init(phase: .snow, intensity: .heavy),
            wind: WindState(speedKmh: 45, gustKmh: 70)
        )
        #expect(DialTheme.cooling(for: .snow, atmosphere: blizzardAtm) == 0.26)

        // Golden hour (4°): cooled overcast plate must differ from clear golden hour plate.
        let clearGolden = DialTheme(altitude: 4, rising: false, cooling: 0, alwaysDark: false)
        let stormGolden = DialTheme(altitude: 4, rising: false, cooling: 0.30, alwaysDark: false)
        let (cr, cg, cb, _) = Color.rgbaComponents(clearGolden.plateTop)
        let (sr, sg, sb, _) = Color.rgbaComponents(stormGolden.plateTop)
        #expect(sr < cr) // cooled sunset loses warm red cast
        #expect(sb > cb) // cooled sunset shifts cooler blue
        #expect(abs(sg - cg) < 0.2)

        // Civil twilight (-2°): cooled overcast twilight must differ from clear twilight.
        let clearTwilight = DialTheme(altitude: -2, rising: false, cooling: 0, alwaysDark: false)
        let rainTwilight = DialTheme(altitude: -2, rising: false, cooling: 0.18, alwaysDark: false)
        let (tr, _, tb, _) = Color.rgbaComponents(clearTwilight.plateTop)
        let (rr, _, rb, _) = Color.rgbaComponents(rainTwilight.plateTop)
        #expect(rr < tr && rb > tb)
    }

    @Test("AtmosphericOptics celestial occlusion, transmittance, plate tints, and rim modes")
    func atmosphericOpticsRules() {
        let clearFace = WeatherFace(outfit: .content, prop: .none, band: .mild, category: .clear,
                                    temperature: 20, freshness: .fresh, forecast: [])
        #expect(AtmosphericOptics.celestialAlpha(for: clearFace) == 0.95)
        #expect(AtmosphericOptics.transmittance(for: clearFace) == 1.0)
        #expect(AtmosphericOptics.plateTint(for: clearFace) == nil)
        #expect(AtmosphericOptics.rimWeatherMode(for: clearFace) == .none)

        let overcastFace = WeatherFace(outfit: .bundled, prop: .none, band: .cool, category: .overcast,
                                       temperature: 10, freshness: .fresh, forecast: [])
        #expect(AtmosphericOptics.celestialAlpha(for: overcastFace) == 0.48)

        let stormFace = WeatherFace(outfit: .bundled, prop: .umbrellaInsideOut, band: .cool, category: .storm,
                                    temperature: 18, freshness: .fresh, forecast: [])
        #expect(AtmosphericOptics.celestialAlpha(for: stormFace) == 0.25)
        #expect(AtmosphericOptics.rimWeatherMode(for: stormFace) == .storm)

        let sandstormAtm = AtmosphericProfile(
            wind: WindState(speedKmh: 45, gustKmh: 68),
            airQuality: .dust(tier: .heavy, blowing: true, hazeUnder: .heavy, visualAttenuation: 1.0)
        )
        let sandstormFace = WeatherFace(outfit: .melting, prop: .none, band: .warm, category: .clear,
                                        temperature: 31, feelsLike: 30, freshness: .fresh, forecast: [],
                                        windSpeed: 45, atmosphere: sandstormAtm)
        #expect(AtmosphericOptics.celestialAlpha(for: sandstormFace) == 0.25)
        #expect(AtmosphericOptics.transmittance(for: sandstormFace) == 0.1)
        #expect(AtmosphericOptics.plateTint(for: sandstormFace) == .init(kind: .dust, mix: 0.34))
        #expect(AtmosphericOptics.rimWeatherMode(for: sandstormFace) == .dust)

        let blizzardAtm = AtmosphericProfile(
            precipitation: .init(phase: .snow, intensity: .heavy),
            wind: WindState(speedKmh: 42, gustKmh: 65)
        )
        let blizzardFace = WeatherFace(outfit: .snowman, prop: .snowDusting, band: .frost, category: .snow,
                                       temperature: -12, feelsLike: -22, freshness: .fresh, forecast: [],
                                       windSpeed: 42, atmosphere: blizzardAtm)
        #expect(AtmosphericOptics.rimWeatherMode(for: blizzardFace) == .icy)
        #expect(AtmosphericOptics.windSlant(for: blizzardFace) > 0.7)

        let galeAtm = AtmosphericProfile(wind: WindState(speedKmh: 55, gustKmh: 72))
        let galeFace = WeatherFace(outfit: .content, prop: .none, band: .mild, category: .clear,
                                   temperature: 18, freshness: .fresh, forecast: [],
                                   windSpeed: 55, atmosphere: galeAtm)
        #expect(AtmosphericOptics.rimWeatherMode(for: galeFace) == .gale)

        // Wet attenuation reduces haze tint by 50% during moderate/heavy rain
        let wetHazeAtm = AtmosphericProfile(
            precipitation: .init(phase: .rain, intensity: .moderate),
            airQuality: .haze(tier: .heavy, visualAttenuation: 0.5)
        )
        let wetHazeFace = WeatherFace(outfit: .content, prop: .umbrella, band: .mild, category: .rain,
                                      temperature: 18, freshness: .fresh, forecast: [],
                                      atmosphere: wetHazeAtm)
        #expect(AtmosphericOptics.plateTint(for: wetHazeFace) == .init(kind: .haze, mix: 0.14))
    }

    @Test("Slice 3: Keeper vignettes, Second-Hand Actors, Minute Movers, Minute Props, and Ambient Living Hand obey all-weather gates")
    func allWeatherCharacterAndCompanionGates() {
        let tz = TimeZone(identifier: "UTC")!
        let date = Date(timeIntervalSince1970: 1_800_000_025) // :25s inside 7s..55s prop window
        let daySky = SkyState(sunAltitude: 45, sunRising: true, sunHourAngle: 0,
                              moonHourAngle: 6, moonAltitude: -20, moonIllumination: 0.3,
                              moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)
        let nightSky = SkyState(sunAltitude: -28, sunRising: false, sunHourAngle: 12,
                                moonHourAngle: 0, moonAltitude: 35, moonIllumination: 0.96,
                                moonPhaseAngle: 180, moonBrightLimbZenithAngle: 0)

        func makeFrame(sky: SkyState, weather: WeatherFace) -> DialFrame {
            DialFrame(date: date, timeZone: tz, sky: sky, weather: weather, printing: nil,
                      seconds: 25, surface: .app, handStyle: .observatory, handForm: .ambient,
                      motion: .live, castSeed: 42, companionsEnabled: true)
        }

        // 1. Blizzard: Keeper suppresses all leisure (incl. stretch), keeps braceHat/peer/snowball;
        // Second-Hand Actors exclude firefly/paperPlane/paperBoat/koi and retain >= 4 hardy actors;
        // Ambient picks livingBranch (not windLeaves).
        let blizzardAtm = AtmosphericProfile(
            precipitation: .init(phase: .snow, intensity: .heavy),
            wind: WindState(speedKmh: 45, gustKmh: 70),
            cloudDensity: .overcast
        )
        let blizzardWx = WeatherFace(outfit: .snowman, prop: .snowDusting, band: .frost, category: .snow,
                                     temperature: -12, feelsLike: -22, freshness: .fresh, forecast: [],
                                     windSpeed: 45, atmosphere: blizzardAtm)
        let blizzardFrame = makeFrame(sky: daySky, weather: blizzardWx)
        let blzVigs = Set(KeeperDirector.eligibleVignettes(for: blizzardFrame).map(\.0))
        #expect(!blzVigs.contains(.stretch))
        #expect(!blzVigs.contains(.boredSleep))
        #expect(!blzVigs.contains(.readBook))
        #expect(blzVigs.contains(.braceHat))
        #expect(blzVigs.contains(.peer))
        #expect(blizzardFrame.livingHand == LivingHand.livingBranch)
        #expect(MinuteHandPropDirector.resolve(for: blizzardFrame, minuteDeg: 90, hourDeg: 300) == nil)

        let blzCtx = SecondHandCast.DrawContext(
            night: false, dusk: false, moonIllumination: 0.3,
            weather: blizzardWx, season: .winter, festival: nil
        )
        let blzActors = SecondHandCast.residentWeights(context: blzCtx).filter { $0.value > 0 }
        #expect(blzActors.count >= 4)
        #expect(blzActors[.firefly] == nil)
        #expect(blzActors[.paperPlane] == nil)
        #expect(blzActors[.paperBoat] == nil)
        #expect(blzActors[.koi] == nil)

        let blzMovers = Set(MinuteMoverDirector.eligibleWeights(for: blizzardFrame, minuteOfHour: 15).map(\.0))
        #expect(blzMovers.count >= 3)
        #expect(!blzMovers.contains(.monarchButterfly))
        #expect(!blzMovers.contains(.sparrow))
        #expect(!blzMovers.contains(.dandelionSeed))

        // 2. Sandstorm: wearsMask suppresses sing/warmCup/popsicle; Ambient picks brassExpress; laundry & windChime suppressed.
        let dustAtm = AtmosphericProfile(
            wind: WindState(speedKmh: 42, gustKmh: 68),
            airQuality: .dust(tier: .heavy, blowing: true, hazeUnder: .heavy, visualAttenuation: 1.0)
        )
        let dustWx = WeatherFace(outfit: .melting, prop: .none, band: .warm, category: .clear,
                                 temperature: 31, feelsLike: 30, freshness: .fresh, forecast: [],
                                 windSpeed: 42, atmosphere: dustAtm, wearsMask: true)
        let dustFrame = makeFrame(sky: daySky, weather: dustWx)
        let dustVigs = Set(KeeperDirector.eligibleVignettes(for: dustFrame).map(\.0))
        #expect(!dustVigs.contains(.sing))
        #expect(!dustVigs.contains(.popsicle))
        #expect(!dustVigs.contains(.readBook))
        #expect(dustVigs.contains(.braceHat))
        #expect(dustFrame.livingHand == LivingHand.brassExpress)
        #expect(MinuteHandPropDirector.resolve(for: dustFrame, minuteDeg: 90, hourDeg: 300) == nil)

        // 3. Gust >= 50 km/h suppresses windChime even when mean wind is below Beaufort 7 (ticket 074).
        let gustyOvercastAtm = AtmosphericProfile(wind: WindState(speedKmh: 38, gustKmh: 58))
        let gustyOvercastWx = WeatherFace(outfit: .content, prop: .none, band: .mild, category: .overcast,
                                          temperature: 16, feelsLike: 14, freshness: .fresh, forecast: [],
                                          windSpeed: 38, atmosphere: gustyOvercastAtm)
        let gustyFrame = makeFrame(sky: daySky, weather: gustyOvercastWx)
        #expect(MinuteHandPropDirector.resolve(for: gustyFrame, minuteDeg: 90, hourDeg: 300) == nil)

        // 4. Foggy night: wipeGlass eligible & widget-friendly; stargaze/starSpark blocked by mist!
        let fogAtm = AtmosphericProfile(fogKind: .mist)
        let fogWx = WeatherFace(outfit: .bundled, prop: .none, band: .cool, category: .mist,
                                temperature: 6, feelsLike: 5, freshness: .fresh, forecast: [],
                                windSpeed: 4, atmosphere: fogAtm)
        let fogNight = makeFrame(sky: nightSky, weather: fogWx)
        let fogVigs = Set(KeeperDirector.eligibleVignettes(for: fogNight).map(\.0))
        #expect(fogVigs.contains(.wipeGlass))
        #expect(fogVigs.contains(.warmHands))
        #expect(!fogVigs.contains(.stargaze))
        #expect(KeeperVignette.wipeGlass.isWidgetFriendly)
        #expect(KeeperVignette.braceHat.isWidgetFriendly)
        #expect(KeeperVignette.warmHands.isWidgetFriendly)
        let fogMovers = Set(MinuteMoverDirector.eligibleWeights(for: fogNight, minuteOfHour: 5).map(\.0))
        #expect(!fogMovers.contains(.starSpark))
    }
}
