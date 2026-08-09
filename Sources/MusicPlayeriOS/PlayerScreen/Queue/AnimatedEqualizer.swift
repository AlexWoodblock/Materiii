import SwiftUI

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
        for (index, config) in EqualizerStyles.barAnimations.enumerated() {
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
