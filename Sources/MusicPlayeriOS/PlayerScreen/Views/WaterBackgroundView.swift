import CoreGraphics
import SwiftUI

struct WaterBackgroundView: View {
    let buckets: [Float32]
    let isPlaying: Bool

    @Environment(\.colorScheme)
    private var colorScheme

    var body: some View {
        TimelineView(.animation(minimumInterval: WaterBackgroundStyles.frameInterval)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let bandEnergies = Self.bandEnergies(from: buckets, isPlaying: isPlaying)
            Canvas { context, size in
                drawBackground(in: &context, size: size)
                drawColorFields(in: &context, size: size, time: time, bandEnergies: bandEnergies)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var palette: WaterBackgroundPalette {
        WaterBackgroundStyles.palette(for: colorScheme)
    }

    private static func bandEnergies(from buckets: [Float32], isPlaying: Bool) -> [CGFloat] {
        guard isPlaying, !buckets.isEmpty else {
            return Array(
                repeating: 0,
                count: WaterBackgroundStyles.frequencyBands.count
            )
        }
        return WaterBackgroundStyles.frequencyBands.map { band in
            let start = min(band.startBucket, buckets.count)
            let end = min(band.endBucket, buckets.count)
            guard start < end else {
                return 0
            }
            var sum: Float = 0
            for index in start ..< end {
                sum += buckets[index]
            }
            let average = CGFloat(sum / Float(end - start))
            return min(1, max(0, average * band.gain))
        }
    }

    private func drawBackground(in context: inout GraphicsContext, size: CGSize) {
        let rect = CGRect(origin: .zero, size: size)
        let gradient = Gradient(colors: [palette.backgroundStart, palette.backgroundEnd])
        context.fill(
            Path(rect),
            with: .linearGradient(
                gradient,
                startPoint: .zero,
                endPoint: CGPoint(
                    x: size.width * WaterBackgroundStyles.backgroundGradientHorizontalRatio,
                    y: size.height
                )
            )
        )
    }

    private func drawColorFields(
        in context: inout GraphicsContext,
        size: CGSize,
        time: TimeInterval,
        bandEnergies: [CGFloat]
    ) {
        let referenceSize = max(size.width, size.height)
        let fieldCount = palette.fieldColors.count
        guard referenceSize > 0, fieldCount > 0 else {
            return
        }

        for field in WaterBackgroundStyles.colorFields {
            let energy = bandEnergies.isEmpty ? 0 : bandEnergies[field.bandIndex % bandEnergies.count]
            let angle = time * field.speed + field.phase
            let center = CGPoint(
                x: (field.centerX + field.driftX * CGFloat(sin(angle))) * size.width,
                y: (
                    field.centerY
                        + field.driftY * CGFloat(cos(angle * WaterBackgroundStyles.driftVerticalRatio))
                ) * size.height
            )
            let radius = referenceSize * field.radius * (1 + field.energyRadiusBoost * energy)
            let opacity = (
                field.baseOpacity + field.energyOpacityBoost * Double(energy)
            ) * palette.fieldOpacityScale
            let color = palette.fieldColors[field.colorIndex % fieldCount]
            let gradient = Gradient(stops: [
                Gradient.Stop(color: color.opacity(opacity), location: 0),
                Gradient.Stop(
                    color: color.opacity(opacity * WaterBackgroundStyles.fieldMidOpacityMultiplier),
                    location: WaterBackgroundStyles.fieldMidStopLocation
                ),
                Gradient.Stop(color: color.opacity(0), location: 1),
            ])
            let rect = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            context.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    gradient,
                    center: center,
                    startRadius: 0,
                    endRadius: radius
                )
            )
        }
    }
}
