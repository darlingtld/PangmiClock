import SwiftUI
import Testing
@testable import DialKit

@Suite("iOS 15 compatibility shims")
struct CompatibilityTests {
    @Test("Color.blendedLegacyRGBA interpolates endpoints, midpoints, clamps out-of-range, and handles grayscale black")
    func legacyColorBlend() {
        let red = Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 1)
        let blue = Color(.sRGB, red: 0, green: 0, blue: 1, opacity: 1)

        let zero = Color.rgbaComponents(Color.blendedLegacyRGBA(red, with: blue, by: 0.0))
        #expect(abs(zero.0 - 1.0) < 0.02)
        #expect(abs(zero.2) < 0.02)

        let mid = Color.rgbaComponents(Color.blendedLegacyRGBA(red, with: blue, by: 0.5))
        #expect(abs(mid.0 - 0.5) < 0.02)
        #expect(abs(mid.1) < 0.02)
        #expect(abs(mid.2 - 0.5) < 0.02)
        #expect(abs(mid.3 - 1.0) < 0.02)

        let one = Color.rgbaComponents(Color.blendedLegacyRGBA(red, with: blue, by: 1.0))
        #expect(abs(one.0) < 0.02)
        #expect(abs(one.2 - 1.0) < 0.02)

        let clampedLo = Color.rgbaComponents(Color.blendedLegacyRGBA(red, with: blue, by: -0.5))
        #expect(abs(clampedLo.0 - 1.0) < 0.02)
        #expect(abs(clampedLo.2) < 0.02)

        let clampedHi = Color.rgbaComponents(Color.blendedLegacyRGBA(red, with: blue, by: 1.5))
        #expect(abs(clampedHi.0) < 0.02)
        #expect(abs(clampedHi.2 - 1.0) < 0.02)

        // Grayscale Color.black (used by GlassWind leaf gradient) must interpolate cleanly toward 0.
        let darkened = Color.rgbaComponents(Color.blendedLegacyRGBA(
            Color(.sRGB, red: 0.8, green: 0.4, blue: 0.2, opacity: 1),
            with: .black, by: 0.25
        ))
        #expect(abs(darkened.0 - 0.6) < 0.02)
        #expect(abs(darkened.1 - 0.3) < 0.02)
        #expect(abs(darkened.2 - 0.15) < 0.02)
        #expect(abs(darkened.3 - 1.0) < 0.02)
    }

    @Test("Color.blended preserves endpoints and moves toward rhs at midpoint")
    func blendedPublicAPI() {
        let red = Color(.sRGB, red: 1, green: 0, blue: 0, opacity: 1)
        let blue = Color(.sRGB, red: 0, green: 0, blue: 1, opacity: 1)

        let atZero = Color.rgbaComponents(red.blended(with: blue, by: 0.0))
        #expect(abs(atZero.0 - 1.0) < 0.02)
        #expect(abs(atZero.2) < 0.02)

        let atMid = Color.rgbaComponents(red.blended(with: blue, by: 0.5))
        #expect(atMid.0 > 0.2 && atMid.0 < 0.8)
        #expect(atMid.2 > 0.2 && atMid.2 < 0.8)

        let atOne = Color.rgbaComponents(red.blended(with: blue, by: 1.0))
        #expect(abs(atOne.0) < 0.02)
        #expect(abs(atOne.2 - 1.0) < 0.02)
    }
}
