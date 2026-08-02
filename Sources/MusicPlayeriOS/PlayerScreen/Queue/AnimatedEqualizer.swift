import SwiftUI

private struct BarAnimation: Sendable {
    let targetHeight: CGFloat
    let duration: Double
    let delay: Double
}

struct AnimatedEqualizer: View {
    let isPlaying: Bool

    @State private var heights: [CGFloat]

    init(isPlaying: Bool) {
        self.isPlaying = isPlaying
        _heights = State(initialValue: Array(
            repeating: EqualizerStyles.restingBarHeight,
            count: EqualizerStyles.barCount
        ))
    }

    var body: some View {
        HStack(spacing: EqualizerStyles.barSpacing) {
            ForEach(0 ..< EqualizerStyles.barCount, id: \.self) { index in
                Rectangle()
                    .frame(
                        width: EqualizerStyles.barWidth,
                        height: EqualizerStyles.barHeightMultiplier * heights[index]
                    )
                    .clipShape(.rect(cornerRadius: EqualizerStyles.barCornerRadius))
            }
        }
        .onChange(of: isPlaying) { _, newValue in
            if newValue {
                startAnimations()
            } else {
                resetHeights()
            }
        }
        .onAppear {
            guard isPlaying else { return }
            startAnimations()
        }
    }

    private func startAnimations() {
        for (index, config) in Self.barAnimations.enumerated() {
            withAnimation(.easeInOut(duration: config.duration)
                .repeatForever(autoreverses: true)
                .delay(config.delay))
            {
                heights[index] = config.targetHeight
            }
        }
    }

    private func resetHeights() {
        withAnimation(.easeInOut(duration: EqualizerStyles.resetAnimationDuration)) {
            for index in heights.indices {
                heights[index] = EqualizerStyles.restingBarHeight
            }
        }
    }
}

extension AnimatedEqualizer {
    private static let barAnimations: [BarAnimation] = [
        BarAnimation(targetHeight: 0.8, duration: 0.4, delay: 0.0),
        BarAnimation(targetHeight: 0.3, duration: 0.3, delay: 0.1),
        BarAnimation(targetHeight: 1.0, duration: 0.5, delay: 0.05),
        BarAnimation(targetHeight: 0.5, duration: 0.35, delay: 0.2),
        BarAnimation(targetHeight: 0.9, duration: 0.45, delay: 0.15),
        BarAnimation(targetHeight: 0.4, duration: 0.4, delay: 0.25),
    ]
}
