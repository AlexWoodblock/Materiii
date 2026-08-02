import SwiftUI

struct EqualizerView: View {
    private static let barSpacing: CGFloat = 3
    private static let barCornerRadius: CGFloat = 3
    private static let minimumBarHeight: CGFloat = 1
    private static let amplitudeGain: CGFloat = 0.75
    private static let glassCornerRadius: CGFloat = 20

    let buckets: [Float32]
    let isPlaying: Bool

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: Self.barSpacing) {
                ForEach(buckets.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: Self.barCornerRadius)
                        .fill(Color.accentColor)
                        .frame(height: barHeight(for: buckets[i], in: geo.size.height))
                }
            }
            .animation(.default, value: isPlaying)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(PlayerStyles.baseUnit)
        }
        .padding(.horizontal, PlayerStyles.squarePadding - Self.glassCornerRadius)
        .aspectRatio(1, contentMode: .fit)
        .background(glassBackground)
        .padding(.horizontal, PlayerStyles.squarePadding)
    }

    private func barHeight(for bucket: Float32, in containerHeight: CGFloat) -> CGFloat {
        guard isPlaying else { return Self.minimumBarHeight }
        return max(
            Self.minimumBarHeight,
            min(containerHeight, containerHeight * CGFloat(bucket) * Self.amplitudeGain)
        )
    }

    private var glassBackground: some View {
        RoundedRectangle(cornerRadius: Self.glassCornerRadius)
            .fill(.ultraThinMaterial)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.baseUnit,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(RoundedRectangle(cornerRadius: Self.glassCornerRadius)
                .stroke(.white.opacity(PlayerStyles.strokeOpacity), lineWidth: PlayerStyles.strokeLineWidth))
    }
}
