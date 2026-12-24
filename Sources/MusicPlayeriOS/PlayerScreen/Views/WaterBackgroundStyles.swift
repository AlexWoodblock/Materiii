import CoreGraphics
import SwiftUI

struct WaterBackgroundPalette {
    let backgroundStart: Color
    let backgroundEnd: Color
    let fieldColors: [Color]
    let fieldOpacityScale: Double
}

enum WaterBackgroundStyles {
    struct FrequencyBand: Sendable {
        let startBucket: Int
        let endBucket: Int
        let gain: CGFloat
    }

    struct ColorField: Sendable {
        let centerX: CGFloat
        let centerY: CGFloat
        let radius: CGFloat
        let driftX: CGFloat
        let driftY: CGFloat
        let speed: Double
        let phase: Double
        let colorIndex: Int
        let bandIndex: Int
        let baseOpacity: Double
        let energyOpacityBoost: Double
        let energyRadiusBoost: CGFloat
    }

    // MARK: - Animation

    static let frameInterval: Double = 1.0 / 30.0
    static let driftVerticalRatio: Double = 1.37

    // MARK: - Background

    static let backgroundGradientHorizontalRatio: CGFloat = 0.35

    // MARK: - Frequency Bands

    static let frequencyBands: [FrequencyBand] = [
        FrequencyBand(startBucket: 0, endBucket: 7, gain: 1.35),
        FrequencyBand(startBucket: 7, endBucket: 15, gain: 1.5),
        FrequencyBand(startBucket: 15, endBucket: 23, gain: 1.65),
        FrequencyBand(startBucket: 23, endBucket: 32, gain: 1.85),
    ]

    // MARK: - Color Fields

    static let colorFields: [ColorField] = [
        ColorField(
            centerX: 0.2,
            centerY: 0.24,
            radius: 0.66,
            driftX: 0.06,
            driftY: 0.05,
            speed: 0.16,
            phase: 0.2,
            colorIndex: 0,
            bandIndex: 0,
            baseOpacity: 0.16,
            energyOpacityBoost: 0.14,
            energyRadiusBoost: 0.22
        ),
        ColorField(
            centerX: 0.82,
            centerY: 0.3,
            radius: 0.58,
            driftX: 0.07,
            driftY: 0.06,
            speed: 0.13,
            phase: 1.7,
            colorIndex: 1,
            bandIndex: 1,
            baseOpacity: 0.15,
            energyOpacityBoost: 0.14,
            energyRadiusBoost: 0.25
        ),
        ColorField(
            centerX: 0.48,
            centerY: 0.62,
            radius: 0.7,
            driftX: 0.05,
            driftY: 0.06,
            speed: 0.11,
            phase: 2.4,
            colorIndex: 2,
            bandIndex: 1,
            baseOpacity: 0.14,
            energyOpacityBoost: 0.12,
            energyRadiusBoost: 0.2
        ),
        ColorField(
            centerX: 0.16,
            centerY: 0.8,
            radius: 0.5,
            driftX: 0.08,
            driftY: 0.05,
            speed: 0.17,
            phase: 3.8,
            colorIndex: 3,
            bandIndex: 2,
            baseOpacity: 0.13,
            energyOpacityBoost: 0.15,
            energyRadiusBoost: 0.28
        ),
        ColorField(
            centerX: 0.86,
            centerY: 0.78,
            radius: 0.46,
            driftX: 0.06,
            driftY: 0.07,
            speed: 0.2,
            phase: 4.5,
            colorIndex: 1,
            bandIndex: 2,
            baseOpacity: 0.12,
            energyOpacityBoost: 0.16,
            energyRadiusBoost: 0.3
        ),
        ColorField(
            centerX: 0.62,
            centerY: 0.12,
            radius: 0.4,
            driftX: 0.09,
            driftY: 0.05,
            speed: 0.23,
            phase: 5.3,
            colorIndex: 0,
            bandIndex: 3,
            baseOpacity: 0.11,
            energyOpacityBoost: 0.18,
            energyRadiusBoost: 0.34
        ),
        ColorField(
            centerX: 0.38,
            centerY: 0.38,
            radius: 0.52,
            driftX: 0.05,
            driftY: 0.08,
            speed: 0.14,
            phase: 0.9,
            colorIndex: 3,
            bandIndex: 0,
            baseOpacity: 0.12,
            energyOpacityBoost: 0.12,
            energyRadiusBoost: 0.18
        ),
    ]

    static let fieldMidStopLocation: Double = 0.45
    static let fieldMidOpacityMultiplier: Double = 0.55

    // MARK: - Palettes

    static let lightPalette = WaterBackgroundPalette(
        backgroundStart: Color(red: 0.97, green: 0.99, blue: 1.0),
        backgroundEnd: Color(red: 0.91, green: 0.96, blue: 1.0),
        fieldColors: [
            Color(red: 0.45, green: 0.74, blue: 1.0),
            Color(red: 0.47, green: 0.88, blue: 0.95),
            Color(red: 0.62, green: 0.69, blue: 1.0),
            Color(red: 0.28, green: 0.62, blue: 0.98),
        ],
        fieldOpacityScale: 1
    )

    static let darkPalette = WaterBackgroundPalette(
        backgroundStart: Color(red: 0.02, green: 0.04, blue: 0.08),
        backgroundEnd: Color(red: 0.02, green: 0.08, blue: 0.15),
        fieldColors: [
            Color(red: 0.05, green: 0.25, blue: 0.62),
            Color(red: 0.04, green: 0.42, blue: 0.48),
            Color(red: 0.18, green: 0.2, blue: 0.65),
            Color(red: 0.1, green: 0.45, blue: 0.72),
        ],
        fieldOpacityScale: 1.3
    )

    static func palette(for colorScheme: ColorScheme) -> WaterBackgroundPalette {
        colorScheme == .dark ? darkPalette : lightPalette
    }
}
