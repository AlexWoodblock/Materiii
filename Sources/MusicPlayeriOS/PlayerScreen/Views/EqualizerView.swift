import SwiftUI

struct EqualizerView: View {
    let buckets: [Float32]
    let isPlaying: Bool

    @Environment(\.playerAccentColor)
    private var accentColor

    var body: some View {
        ZStack {
            GeometryReader { geo in
                spectrumBars(containerHeight: geo.size.height)
                    .scaleEffect(EqualizerViewStyles.backdropScale)
                    .saturation(EqualizerViewStyles.backdropSaturation)
                    .blur(radius: EqualizerViewStyles.backdropBlurRadius)
                    .opacity(EqualizerViewStyles.backdropOpacity)
                    .clipShape(RoundedRectangle(cornerRadius: EqualizerViewStyles.glassCornerRadius))
            }
            .padding(.horizontal, PlayerStyles.squarePadding - EqualizerViewStyles.glassCornerRadius)

            glassBackground

            GeometryReader { geo in
                spectrumBars(containerHeight: geo.size.height)
            }
            .padding(.horizontal, PlayerStyles.squarePadding - EqualizerViewStyles.glassCornerRadius)
        }
        .animation(.linear(duration: EqualizerViewStyles.bucketTransitionDuration), value: buckets)
        .animation(.easeOut(duration: EqualizerViewStyles.playingTransitionDuration), value: isPlaying)
        .aspectRatio(1, contentMode: .fit)
    }

    private func spectrumBars(containerHeight: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: EqualizerViewStyles.barSpacing) {
            ForEach(buckets.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: EqualizerViewStyles.barCornerRadius)
                    .fill(accentColor)
                    .frame(height: barHeight(for: buckets[i], in: containerHeight))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(PlayerStyles.baseUnit)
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
            .overlay(
                RoundedRectangle(cornerRadius: EqualizerViewStyles.glassCornerRadius)
                    .stroke(
                        PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                        lineWidth: PlayerStyles.strokeLineWidth
                    )
            )
    }
}
