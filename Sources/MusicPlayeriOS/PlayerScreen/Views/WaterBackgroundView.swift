import Combine
import CoreGraphics
import Foundation
import SwiftUI

struct WaterBackgroundView: View {
    let buckets: [Float32]
    let isPlaying: Bool
    let isSlowedDown: Bool

    @Environment(\.colorScheme)
    private var colorScheme

    @Environment(\.playerAccentColor)
    private var accentColor

    @State private var isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled

    @State private var animationState = WaterAnimationState(
        layerCount: WaterBackgroundStyles.layerFractions.count
    )

    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: isSlowedDown
                    ? WaterBackgroundStyles.slowedFrameInterval
                    : WaterBackgroundStyles.frameInterval,
                paused: isLowPowerModeEnabled
            )
        ) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let targetEnergy = Self.energy(from: buckets, isPlaying: isPlaying)
            let state = animationState
            Canvas { context, size in
                let frame = state.update(targetEnergy: targetEnergy, time: time)
                drawBackground(in: &context, size: size)
                if !isLowPowerModeEnabled {
                    drawWaves(in: &context, size: size, energy: frame.energy, phases: frame.phases)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var palette: WaterBackgroundPalette {
        WaterBackgroundStyles.palette(for: colorScheme)
    }

    private static func energy(from buckets: [Float32], isPlaying: Bool) -> CGFloat {
        guard isPlaying, !buckets.isEmpty else {
            return 0
        }
        let sum = buckets.reduce(Float(0), +)
        let average = CGFloat(sum / Float(buckets.count))
        return min(1, max(0, average * WaterBackgroundStyles.energyGain))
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

    private func drawWaves(
        in context: inout GraphicsContext,
        size: CGSize,
        energy: CGFloat,
        phases: [Double]
    ) {
        for layer in WaterBackgroundStyles.layerFractions.indices {
            let fillPath = wavePath(for: layer, size: size, energy: energy, phases: phases)
            let baselineY = size.height * WaterBackgroundStyles.layerFractions[layer]
            let fillOpacity = WaterBackgroundStyles.layerFillOpacities[layer]
                + Double(energy) * WaterBackgroundStyles.energyOpacityBoost
            let fillGradient = Gradient(stops: [
                Gradient.Stop(
                    color: accentColor.opacity(
                        fillOpacity * WaterBackgroundStyles.waveGradientCrestOpacityMultiplier
                    ),
                    location: 0
                ),
                Gradient.Stop(
                    color: accentColor.opacity(fillOpacity),
                    location: WaterBackgroundStyles.waveGradientPeakLocation
                ),
                Gradient.Stop(
                    color: accentColor.opacity(
                        fillOpacity * WaterBackgroundStyles.waveGradientBottomOpacityMultiplier
                    ),
                    location: 1
                ),
            ])
            context.fill(
                fillPath,
                with: .linearGradient(
                    fillGradient,
                    startPoint: CGPoint(x: 0, y: baselineY),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
        }
    }

    private func wavePath(
        for layer: Int,
        size: CGSize,
        energy: CGFloat,
        phases: [Double]
    ) -> Path {
        let baselineY = size.height * WaterBackgroundStyles.layerFractions[layer]
        let amplitude = size.height * (
            WaterBackgroundStyles.baseAmplitudeFraction
                + energy * WaterBackgroundStyles.energyAmplitudeBoostFraction
        ) * WaterBackgroundStyles.layerAmplitudeScales[layer]
        let layerPhase = layer < phases.count ? phases[layer] : 0
        let phase = layerPhase + WaterBackgroundStyles.layerPhaseOffsets[layer]
        let secondaryPhase = -layerPhase * WaterBackgroundStyles.secondarySpeedRatio
            + WaterBackgroundStyles.layerPhaseOffsets[layer]
        let frequency = WaterBackgroundStyles.primaryFrequency
        let secondaryFrequency = frequency * WaterBackgroundStyles.secondaryFrequencyRatio
        let secondaryAmplitude = amplitude * WaterBackgroundStyles.secondaryAmplitudeRatio
        let sampleCount = WaterBackgroundStyles.waveSampleCount

        var fillPath = Path()
        fillPath.move(to: CGPoint(x: 0, y: size.height))

        for sample in 0 ... sampleCount {
            let progress = CGFloat(sample) / CGFloat(sampleCount)
            let x = size.width * progress
            let primaryAngle = Double(progress) * 2 * Double.pi * frequency
            let primaryOffset = CGFloat(sin(primaryAngle + phase)) * amplitude
            let secondaryOffset = CGFloat(sin(primaryAngle * secondaryFrequency + secondaryPhase)) * secondaryAmplitude
            let point = CGPoint(x: x, y: baselineY + primaryOffset + secondaryOffset)
            fillPath.addLine(to: point)
        }

        fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
        fillPath.closeSubpath()
        return fillPath
    }
}

private final class WaterAnimationState {
    private var energy: CGFloat = 0
    private var phases: [Double]
    private var lastUpdateTime: TimeInterval?

    init(layerCount: Int) {
        phases = Array(repeating: 0, count: layerCount)
    }

    func update(targetEnergy: CGFloat, time: TimeInterval) -> (energy: CGFloat, phases: [Double]) {
        if let lastUpdateTime {
            let deltaTime = min(
                max(0, time - lastUpdateTime),
                WaterBackgroundStyles.maximumEnergyDeltaTime
            )
            let blend = 1 - exp(
                -deltaTime / WaterBackgroundStyles.energySmoothingTimeConstant
            )
            energy += (targetEnergy - energy) * blend

            let speedFactor = WaterBackgroundStyles.pausedSpeedScale
                + (1 - WaterBackgroundStyles.pausedSpeedScale) * Double(energy)
            for index in phases.indices {
                let speed = WaterBackgroundStyles.primarySpeed
                    * WaterBackgroundStyles.layerSpeedScales[index]
                    * speedFactor
                phases[index] += deltaTime * speed
            }
        }
        lastUpdateTime = time
        return (energy: energy, phases: phases)
    }
}
