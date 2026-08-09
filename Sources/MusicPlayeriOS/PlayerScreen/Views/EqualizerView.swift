import SwiftUI

struct EqualizerView: View {
    let buckets: [Float32]
    let isPlaying: Bool

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: EqualizerViewStyles.barSpacing) {
                ForEach(buckets.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: EqualizerViewStyles.barCornerRadius)
                        .fill(Color.accentColor)
                        .frame(height: barHeight(for: buckets[i], in: geo.size.height))
                }
            }
            .animation(.default, value: isPlaying)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(PlayerStyles.baseUnit)
        }
        .padding(.horizontal, PlayerStyles.squarePadding - EqualizerViewStyles.glassCornerRadius)
        .aspectRatio(1, contentMode: .fit)
        .background(glassBackground)
        .padding(.horizontal, PlayerStyles.squarePadding)
    }

    private func barHeight(for bucket: Float32, in containerHeight: CGFloat) -> CGFloat {
        guard isPlaying else { return EqualizerViewStyles.minimumBarHeight }
        return max(
            EqualizerViewStyles.minimumBarHeight,
            min(containerHeight, containerHeight * CGFloat(bucket) * EqualizerViewStyles.amplitudeGain)
        )
    }

    private var glassBackground: some View {
        RoundedRectangle(cornerRadius: EqualizerViewStyles.glassCornerRadius)
            .fill(PlayerStyles.glassMaterial)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.baseUnit,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(RoundedRectangle(cornerRadius: EqualizerViewStyles.glassCornerRadius)
                .stroke(
                    PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                    lineWidth: PlayerStyles.strokeLineWidth
                ))
    }
}
