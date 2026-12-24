import CoreGraphics
import SwiftUI

class ImportStyles {
    private init() {}

    static let baseUnit: CGFloat = 4

    static let interSectionSpacing: CGFloat = 5 * baseUnit
    static let innerSectionSpacing: CGFloat = baseUnit
    static let padding: CGFloat = 4 * baseUnit
    static let destinationRowHeight: CGFloat = 10 * baseUnit
    static let sheetCornerRadius: CGFloat = 16
    static let sheetDetentFraction: Double = 0.4
    static let iconSize: CGFloat = 6 * baseUnit
    static let buttonMinHeight: CGFloat = 11 * baseUnit

    static let overlayOpacity: Double = 0.3
    static let overlayFadeDuration: Double = 0.2
    static let touchBlockerOpacity: Double = 0.001
    static let contentScale: CGFloat = 0.92
    static let contentDimmedOpacity: Double = 0.6
    static let contentFadeDuration: Double = 0.2
    static let scaleAnimationResponse: Double = 0.35
    static let scaleAnimationDamping: Double = 0.8

    static let progressRingLineWidth: CGFloat = 2 * baseUnit
    static let progressRingStartColor: Color = .accentColor
    static let progressRingEndColor = Color(red: 0.5, green: 0.88, blue: 1.0)
    static let progressRingGradientStartAngleDegrees: Double = -90
    static let progressRingGradientEndAngleDegrees: Double = 270
    static let progressRingTopGapFraction: CGFloat = 0.04
    static let progressRingAnimationDuration: Double = 0.16
    static let progressRingGlowColor: Color = .accentColor
    static let progressRingGlowOpacity: Double = 0.35
    static let progressRingGlowRadius: CGFloat = 3 * baseUnit

    static let musicDirectoryName = "Music"
}
