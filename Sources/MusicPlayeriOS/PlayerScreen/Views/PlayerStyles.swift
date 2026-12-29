import CoreGraphics
import SwiftUI

class PlayerStyles {
    private init() {}

    // MARK: - Base

    static let baseUnit: CGFloat = 4

    // MARK: - Spacing

    static let interSectionSpacing: CGFloat = 5 * baseUnit
    static let innerSectionSpacing: CGFloat = baseUnit
    static let glassButtonSpacing: CGFloat = 15 * baseUnit
    static let bottomRowVerticalSpacing: CGFloat = 10 * baseUnit
    static let pillHorizontalSpacing: CGFloat = 8 * baseUnit
    static let pillEdgePadding: CGFloat = 5 * baseUnit
    static let pillVerticalPadding: CGFloat = 3 * baseUnit
    static let squarePadding: CGFloat = 10 * baseUnit
    static let emptyStateButtonSpacing: CGFloat = 4 * baseUnit
    static let emptyStateButtonHorizontalPadding: CGFloat = 5 * baseUnit
    static let emptyStateButtonVerticalPadding: CGFloat = 3 * baseUnit
    static let emptyStateButtonIconSpacing: CGFloat = 2 * baseUnit

    // MARK: - Icon & Button Sizes

    static let smallIconSize: CGFloat = 7 * baseUnit
    static let largeIconSize: CGFloat = 14 * baseUnit
    static let smallerIconSize: CGFloat = 5 * baseUnit
    static let visualizationBackgroundIconSize: CGFloat = 3.5 * baseUnit
    static let visualizationHistogramIconSize: CGFloat = 2.75 * baseUnit
    static let visualizationBackgroundIconOffsetY: CGFloat = baseUnit
    static let visualizationHistogramIconOffsetY: CGFloat = -0.5 * baseUnit
    static let glassRadiusSmall: CGFloat = 14 * baseUnit
    static let glassRadiusLarge: CGFloat = 20 * baseUnit
    static let emptyStateButtonMaxWidth: CGFloat = 60 * baseUnit
    static let sheetCornerRadius: CGFloat = 16
    static let bottomSheetCornerRadius: CGFloat = 32

    // MARK: - Gesture Thresholds

    static let swipeTranslationThreshold: CGFloat = 4 * baseUnit
    static let swipeVelocityThreshold: CGFloat = 300
    static let swipeMaxHorizontalAngle: CGFloat = 45 * .pi / 180
    static let swipeMaxHorizontalSlope: CGFloat = tan(swipeMaxHorizontalAngle)

    // MARK: - Animation

    static let buttonPressedScale: CGFloat = 0.9
    static let buttonSpringResponse: Double = 0.3
    static let buttonSpringDamping: Double = 0.5
    static let metadataTransitionDuration: Double = 0.28
    static let accentColorTransitionDuration: Double = 0.35
    static let equalizerFrameInterval: Double = 1.0 / 60.0
    static let slowedEqualizerFrameInterval: Double = 1.0 / 15.0
    static let chartTransitionOffset: CGFloat = 7 * baseUnit
    static let chartTransitionPushDuration: Double = 0.16
    static let chartTransitionSpringResponse: Double = 0.4
    static let chartTransitionSpringDamping: Double = 0.6
    static let playbackBounceScale: CGFloat = 0.97
    static let playbackBounceShrinkDuration: Double = 0.1
    static let playbackBounceSpringResponse: Double = 0.35
    static let playbackBounceSpringDamping: Double = 0.55
    static let queueSpringResponse: Double = 0.35
    static let queueSpringDamping: Double = 0.7
    static let themeSwitcherSpringResponse: Double = 0.32
    static let themeSwitcherSpringDamping: Double = 0.72
    static let themeSwitcherOptionTransitionScale: CGFloat = 0.7

    // MARK: - Sheet

    static let sheetDetentFraction: Double = 0.65
    static let fileBrowserDetentFraction: Double = 0.9
    static let sheetTopPadding: CGFloat = 6 * baseUnit
    static let queueEstimatedRowHeight: CGFloat = 16 * baseUnit
    static let queueListTopMargin: CGFloat = 2 * baseUnit
    static let queueHeaderFadeHeight: CGFloat = 2 * baseUnit
    static let queueRowVerticalPadding: CGFloat = 2 * baseUnit
    static let queueRowHorizontalPadding: CGFloat = 4 * baseUnit
    static let queueTrackIndexWidth: CGFloat = 8 * baseUnit
    static let queueHeaderButtonIconSize: CGFloat = 22
    static let queueHeaderButtonSpacing: CGFloat = 5 * baseUnit
    static let queueLoopIndicatorSize: CGFloat = 7 * baseUnit
    static let queueLoopIndicatorVerticalPadding: CGFloat = 4 * baseUnit

    // MARK: - Layout

    static let controlsPadding: CGFloat = 4 * baseUnit
    static let landscapeChartMaxWidthFraction: CGFloat = 0.45
    static let landscapeChartHorizontalPadding: CGFloat = 4 * baseUnit
    static let landscapeInterSectionSpacing: CGFloat = 3 * baseUnit
    static let landscapeChartPillSpacing: CGFloat = 5 * baseUnit
    static let landscapeBottomRowVerticalSpacing: CGFloat = 4 * baseUnit
    static let landscapeControlsPadding: CGFloat = 2 * baseUnit

    // MARK: - Line Widths

    static let strokeLineWidth: CGFloat = 1

    // MARK: - Opacities

    static let disabledOpacity: Double = 0.5
    static let shadowOpacity: Double = 0.15
    static let strokeOpacity: Double = 0.3

    // MARK: - Materials

    static let glassMaterial: Material = .ultraThinMaterial

    // MARK: - Colors

    static let glassStrokeColor: Color = .white
    static let overlayColor: Color = .black
    static let overlayContentColor: Color = .white
    static let queueRowSeparatorTint: Color = .primary.opacity(0.1)
}
