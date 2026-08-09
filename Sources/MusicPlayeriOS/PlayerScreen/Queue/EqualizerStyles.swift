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

struct BarAnimationConfig: Sendable {
    let targetHeight: CGFloat
    let duration: Double
    let delay: Double
}

extension EqualizerStyles {
    static let barAnimations: [BarAnimationConfig] = [
        BarAnimationConfig(targetHeight: 0.8, duration: 0.4, delay: 0.0),
        BarAnimationConfig(targetHeight: 0.3, duration: 0.3, delay: 0.1),
        BarAnimationConfig(targetHeight: 1.0, duration: 0.5, delay: 0.05),
        BarAnimationConfig(targetHeight: 0.5, duration: 0.35, delay: 0.2),
        BarAnimationConfig(targetHeight: 0.9, duration: 0.45, delay: 0.15),
        BarAnimationConfig(targetHeight: 0.4, duration: 0.4, delay: 0.25),
    ]
}
