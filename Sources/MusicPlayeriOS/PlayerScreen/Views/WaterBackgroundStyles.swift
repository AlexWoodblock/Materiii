import CoreGraphics
import SwiftUI

struct WaterBackgroundPalette {
    let backgroundStart: Color
    let backgroundEnd: Color
}

enum WaterBackgroundStyles {
    // MARK: - Animation

    static let frameInterval: Double = 1.0 / 30.0
    static let slowedFrameInterval: Double = 1.0 / 10.0
    static let energyGain: CGFloat = 1.5
    static let energySmoothingTimeConstant: TimeInterval = 0.09
    static let maximumEnergyDeltaTime: TimeInterval = 0.1
    static let pausedSpeedScale: Double = 0.12

    // MARK: - Background

    static let backgroundGradientHorizontalRatio: CGFloat = 0.35

    // MARK: - Waves

    static let layerFractions: [CGFloat] = [0.32, 0.47, 0.62, 0.78]
    static let layerAmplitudeScales: [CGFloat] = [0.75, 1.0, 1.15, 0.9]
    static let layerSpeedScales: [Double] = [0.8, 1.0, 0.7, 1.15]
    static let layerPhaseOffsets: [Double] = [0, 1.7, 3.4, 4.8]
    static let layerFillOpacities: [Double] = [0.085, 0.07, 0.06, 0.05]

    static let baseAmplitudeFraction: CGFloat = 0.005
    static let energyAmplitudeBoostFraction: CGFloat = 0.05
    static let primaryFrequency: Double = 1.35
    static let secondaryFrequencyRatio: Double = 1.9
    static let secondaryAmplitudeRatio: CGFloat = 0.42
    static let secondarySpeedRatio: Double = 0.65
    static let primarySpeed: Double = 0.55
    static let waveSampleCount = 56

    // MARK: - Frequency Shape Response

    static let frequencyShapeGain: CGFloat = 1.0
    static let shapeSmoothingTimeConstant: TimeInterval = 0.14
    static let lowFrequencyShapeBoost: Double = 0.4
    static let midFrequencyShapeBoost: Double = 0.45
    static let highFrequencyShapeBoost: Double = 0.6
    static let shapePhaseDanceRange: Double = 1.1
    static let tertiaryFrequencyRatio: Double = 2.7
    static let tertiaryAmplitudeRatio: CGFloat = 0.24
    static let tertiarySpeedRatio: Double = 1.45

    // MARK: - Energy Response

    static let energyOpacityBoost: Double = 0.09
    static let waveGradientBottomOpacityMultiplier: Double = 0.28
    static let waveGradientCrestOpacityMultiplier: Double = 0.22
    static let waveGradientPeakLocation: Double = 0.4

    // MARK: - Palettes

    static let lightPalette = WaterBackgroundPalette(
        backgroundStart: Color(red: 0.97, green: 0.99, blue: 1.0),
        backgroundEnd: Color(red: 0.91, green: 0.96, blue: 1.0)
    )

    static let darkPalette = WaterBackgroundPalette(
        backgroundStart: Color(red: 0.02, green: 0.04, blue: 0.08),
        backgroundEnd: Color(red: 0.02, green: 0.08, blue: 0.15)
    )

    static func palette(for colorScheme: ColorScheme) -> WaterBackgroundPalette {
        colorScheme == .dark ? darkPalette : lightPalette
    }
}
