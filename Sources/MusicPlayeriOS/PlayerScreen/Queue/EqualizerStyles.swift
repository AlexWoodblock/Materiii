import CoreGraphics

enum EqualizerStyles {
    static let barCount = 6
    static let barWidth: CGFloat = 2
    static let barSpacing: CGFloat = 1.5
    static let barHeightMultiplier: CGFloat = 8
    static let barCornerRadius: CGFloat = 1

    // MARK: - Animation

    static let restingBarHeight: CGFloat = 0.3
    static let resetAnimationDuration: Double = 0.2
}
