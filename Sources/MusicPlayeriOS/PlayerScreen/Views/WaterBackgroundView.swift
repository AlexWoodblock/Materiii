import Combine
import CoreGraphics
import Foundation
import SwiftUI

struct WaterBackgroundView: View {
    let buckets: [Float32]
    let isPlaying: Bool
    let isSlowedDown: Bool
    let showsWaves: Bool

    @Environment(\.colorScheme)
    private var colorScheme

    @Environment(\.playerAccentColor)
    private var accentColor

    @State private var isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled

    @State private var animationState = WaterAnimationState(
        layerCount: WaterBackgroundStyles.layerFractions.count
    )

    private var shouldPauseAnimation: Bool {
        isLowPowerModeEnabled || !showsWaves
    }

    private var shouldShowWaves: Bool {
        showsWaves && !isLowPowerModeEnabled
    }

    var body: some View {
        TimelineView(
            .animation(
                minimumInterval: isSlowedDown
                    ? WaterBackgroundStyles.slowedFrameInterval
                    : WaterBackgroundStyles.frameInterval,
                paused: shouldPauseAnimation
            )
        ) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let targetEnergy = Self.energy(from: buckets, isPlaying: isPlaying)
            let targetShape = Self.frequencyShape(from: buckets, isPlaying: isPlaying)
            let state = animationState
            Canvas { context, size in
                let frame = state.update(targetEnergy: targetEnergy, targetShape: targetShape, time: time)
                drawBackground(in: &context, size: size)
                if shouldShowWaves {
                    drawWaves(
                        in: &context,
                        size: size,
                        energy: frame.energy,
                        shape: frame.shape,
                        phases: frame.phases
                    )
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

    private static func frequencyShape(from buckets: [Float32], isPlaying: Bool) -> WaterFrequencyShape {
        guard isPlaying, !buckets.isEmpty else {
            return WaterFrequencyShape()
        }

        let lowEnd = buckets.count / 3
        let midEnd = buckets.count * 2 / 3
        let gain = WaterBackgroundStyles.frequencyShapeGain
        return WaterFrequencyShape(
            low: min(1, bandAverage(buckets, start: 0, end: lowEnd) * gain),
            mid: min(1, bandAverage(buckets, start: lowEnd, end: midEnd) * gain),
            high: min(1, bandAverage(buckets, start: midEnd, end: buckets.count) * gain)
        )
    }

    private static func bandAverage(_ buckets: [Float32], start: Int, end: Int) -> CGFloat {
        guard start < end else {
            return 0
        }
        let sum = buckets[start ..< end].reduce(Float(0), +)
        return CGFloat(sum / Float(end - start))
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
        shape: WaterFrequencyShape,
        phases: [Double]
    ) {
        for layer in WaterBackgroundStyles.layerFractions.indices {
            let fillPath = wavePath(for: layer, size: size, energy: energy, shape: shape, phases: phases)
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
        shape: WaterFrequencyShape,
        phases: [Double]
    ) -> Path {
        let baselineY = size.height * WaterBackgroundStyles.layerFractions[layer]
        let amplitude = size.height * (
            WaterBackgroundStyles.baseAmplitudeFraction
                + energy * WaterBackgroundStyles.energyAmplitudeBoostFraction
        ) * WaterBackgroundStyles.layerAmplitudeScales[layer]
        let layerPhase = layer < phases.count ? phases[layer] : 0
        let baseFrequency = WaterBackgroundStyles.primaryFrequency
        let frequency = baseFrequency * (
            1 + Double(shape.low) * WaterBackgroundStyles.lowFrequencyShapeBoost
        )
        let secondaryFrequency = baseFrequency * WaterBackgroundStyles.secondaryFrequencyRatio * (
            1 + Double(shape.mid) * WaterBackgroundStyles.midFrequencyShapeBoost
        )
        let tertiaryFrequency = baseFrequency * WaterBackgroundStyles.tertiaryFrequencyRatio * (
            1 + Double(shape.high) * WaterBackgroundStyles.highFrequencyShapeBoost
        )
        let shapePhase = Double(shape.mid) * WaterBackgroundStyles.shapePhaseDanceRange
        let phase = layerPhase + WaterBackgroundStyles.layerPhaseOffsets[layer] + shapePhase
        let secondaryPhase = -layerPhase * WaterBackgroundStyles.secondarySpeedRatio
            + WaterBackgroundStyles.layerPhaseOffsets[layer]
            + Double(shape.low) * WaterBackgroundStyles.shapePhaseDanceRange
        let tertiaryPhase = layerPhase * WaterBackgroundStyles.tertiarySpeedRatio
            + WaterBackgroundStyles.layerPhaseOffsets[layer]
            + Double(shape.high) * WaterBackgroundStyles.shapePhaseDanceRange
        let secondaryAmplitude = amplitude * WaterBackgroundStyles.secondaryAmplitudeRatio
        let tertiaryAmplitude = amplitude * WaterBackgroundStyles.tertiaryAmplitudeRatio * (0.25 + shape.high)
        let sampleCount = WaterBackgroundStyles.waveSampleCount

        var fillPath = Path()
        fillPath.move(to: CGPoint(x: 0, y: size.height))

        for sample in 0 ... sampleCount {
            let progress = CGFloat(sample) / CGFloat(sampleCount)
            let x = size.width * progress
            let primaryAngle = Double(progress) * 2 * Double.pi * frequency
            let primaryOffset = CGFloat(sin(primaryAngle + phase)) * amplitude
            let secondaryOffset = CGFloat(sin(primaryAngle * secondaryFrequency + secondaryPhase)) * secondaryAmplitude
            let tertiaryOffset = CGFloat(sin(primaryAngle * tertiaryFrequency + tertiaryPhase)) * tertiaryAmplitude
            let point = CGPoint(
                x: x,
                y: baselineY + primaryOffset + secondaryOffset + tertiaryOffset
            )
            fillPath.addLine(to: point)
        }

        fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
        fillPath.closeSubpath()
        return fillPath
    }
}

private struct WaterFrequencyShape {
    var low: CGFloat = 0
    var mid: CGFloat = 0
    var high: CGFloat = 0

    func blended(toward target: WaterFrequencyShape, by amount: CGFloat) -> WaterFrequencyShape {
        WaterFrequencyShape(
            low: low + (target.low - low) * amount,
            mid: mid + (target.mid - mid) * amount,
            high: high + (target.high - high) * amount
        )
    }
}

private final class WaterAnimationState {
    private var energy: CGFloat = 0
    private var shape = WaterFrequencyShape()
    private var phases: [Double]
    private var lastUpdateTime: TimeInterval?

    init(layerCount: Int) {
        phases = Array(repeating: 0, count: layerCount)
    }

    func update(
        targetEnergy: CGFloat,
        targetShape: WaterFrequencyShape,
        time: TimeInterval
    ) -> (energy: CGFloat, shape: WaterFrequencyShape, phases: [Double]) {
        if let lastUpdateTime {
            let deltaTime = min(
                max(0, time - lastUpdateTime),
                WaterBackgroundStyles.maximumEnergyDeltaTime
            )
            let blend = 1 - exp(
                -deltaTime / WaterBackgroundStyles.energySmoothingTimeConstant
            )
            energy += (targetEnergy - energy) * blend
            let shapeBlend = 1 - exp(
                -deltaTime / WaterBackgroundStyles.shapeSmoothingTimeConstant
            )
            shape = shape.blended(toward: targetShape, by: shapeBlend)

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
        return (energy: energy, shape: shape, phases: phases)
    }
}
