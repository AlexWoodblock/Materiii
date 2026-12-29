import Accelerate
import Foundation

final class AudioAnalyzer: @unchecked Sendable {
    private static let bucketCount = 32
    private static let sampleRate = 44100
    private static let freqMin: Float = 20
    private static let freqMax: Float = 20000
    private static let smoothingDecay: Float = 0.45
    private static let smoothingFactor: Float = 0.55
    private static let spectralTiltDecibelsPerOctave: Float = 3.3
    private static let dynamicRangeDecibels: Float = 23
    private static let minimumLinearMagnitude: Float = 1e-6
    private static let amplitudeGateLowerRMS: Float = 0.001
    private static let amplitudeGateUpperRMS: Float = 0.012

    private let fftSize = 1024
    private let log2n: vDSP_Length
    private let fftSetup: FFTSetup
    private var window: [Float]
    private var readBuffer: [Float]
    private var realp: [Float]
    private var imagp: [Float]
    private var magnitudes: [Float]

    private struct BucketRange {
        let start: Int
        let count: Int
        var isEmpty: Bool {
            count == 0 // swiftlint:disable:this empty_count
        }
    }

    private let bucketRanges: [BucketRange]
    private let bucketTiltDecibels: [Float]

    private let lock = NSLock()
    private var smoothed: [Float]
    private var latest: [Float]

    init() {
        log2n = vDSP_Length(log2(Float(fftSize)))
        guard let setup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2)) else {
            fatalError("Failed to create FFT setup")
        }
        fftSetup = setup

        window = [Float](repeating: 0, count: fftSize)
        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        readBuffer = [Float](repeating: 0, count: fftSize)
        realp = [Float](repeating: 0, count: fftSize / 2)
        imagp = [Float](repeating: 0, count: fftSize / 2)
        magnitudes = [Float](repeating: 0, count: fftSize / 2)

        smoothed = [Float](repeating: 0, count: Self.bucketCount)
        latest = [Float](repeating: 0, count: Self.bucketCount)

        bucketRanges = Self.computeBucketRanges(
            sampleRate: Self.sampleRate,
            fftSize: fftSize,
            bucketCount: Self.bucketCount,
            freqMin: Self.freqMin,
            freqMax: Self.freqMax
        )
        bucketTiltDecibels = Self.computeBucketTiltDecibels(
            bucketCount: Self.bucketCount,
            freqMin: Self.freqMin,
            freqMax: Self.freqMax
        )
    }

    func process(accumulator: AudioSampleAccumulator) {
        let count = accumulator.readLatest(into: &readBuffer, maxCount: fftSize)
        guard count == fftSize else { return }

        var rms: Float = 0
        vDSP_rmsqv(readBuffer, 1, &rms, vDSP_Length(fftSize))
        let amplitudeGate = Self.amplitudeGate(rms: rms)

        vDSP_vmul(readBuffer, 1, window, 1, &readBuffer, 1, vDSP_Length(fftSize))

        realp.withUnsafeMutableBufferPointer { realBuf in
            imagp.withUnsafeMutableBufferPointer { imagBuf in
                guard let realBase = realBuf.baseAddress,
                      let imagBase = imagBuf.baseAddress else { return }
                var splitComplex = DSPSplitComplex(realp: realBase, imagp: imagBase)
                readBuffer.withUnsafeBufferPointer { src in
                    guard let base = src.baseAddress else { return }
                    let complexPtr = UnsafeRawPointer(base).assumingMemoryBound(to: DSPComplex.self)
                    vDSP_ctoz(complexPtr, 1, &splitComplex, 1, vDSP_Length(fftSize / 2))
                }

                vDSP_fft_zrip(fftSetup, &splitComplex, 1, log2n, FFTDirection(kFFTDirection_Forward))
            }
        }

        vDSP_vdist(realp, 1, imagp, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))

        var bucketAvgs = [Float](repeating: 0, count: Self.bucketCount)

        for (i, range) in bucketRanges.enumerated() {
            guard !range.isEmpty else { continue }
            var sum: Float = 0
            for j in 0 ..< range.count {
                let binIndex = range.start + j + 1
                guard binIndex < fftSize / 2 else { continue }
                sum += magnitudes[binIndex]
            }
            bucketAvgs[i] = sum / Float(range.count)
        }

        let maxAvg = bucketAvgs.max() ?? 0
        vDSP_vsmul(smoothed, 1, [Self.smoothingDecay], &smoothed, 1, vDSP_Length(Self.bucketCount))

        if maxAvg > 0, amplitudeGate > 0 {
            for i in 0 ..< Self.bucketCount {
                let linearNormalized = max(bucketAvgs[i] / maxAvg, Self.minimumLinearMagnitude)
                let relativeDecibels = 20 * log10(linearNormalized)
                let weightedDecibels = relativeDecibels + bucketTiltDecibels[i]
                let normalized = min(
                    1,
                    max(
                        0,
                        (weightedDecibels + Self.dynamicRangeDecibels) / Self.dynamicRangeDecibels
                    )
                )
                smoothed[i] += Self.smoothingFactor * normalized * amplitudeGate
            }
        }

        lock.lock()
        latest = smoothed
        lock.unlock()
    }

    func readBuckets() -> [Float] {
        lock.lock()
        let copy = latest
        lock.unlock()
        return copy
    }

    func reset() {
        lock.lock()
        smoothed = [Float](repeating: 0, count: Self.bucketCount)
        latest = [Float](repeating: 0, count: Self.bucketCount)
        lock.unlock()
    }

    private static func amplitudeGate(rms: Float) -> Float {
        let normalized = min(
            1,
            max(
                0,
                (rms - amplitudeGateLowerRMS) / (amplitudeGateUpperRMS - amplitudeGateLowerRMS)
            )
        )
        return normalized * normalized * (3 - 2 * normalized)
    }

    private static func computeBucketTiltDecibels(
        bucketCount: Int,
        freqMin: Float,
        freqMax: Float
    ) -> [Float] {
        let ratio = pow(freqMax / freqMin, 1.0 / Float(bucketCount))
        return (0 ..< bucketCount).map { index in
            let lowFrequency = freqMin * pow(ratio, Float(index))
            let highFrequency = freqMin * pow(ratio, Float(index + 1))
            let centerFrequency = sqrt(lowFrequency * highFrequency)
            let octaves = log2(centerFrequency / freqMin)
            return spectralTiltDecibelsPerOctave * octaves
        }
    }

    private static func computeBucketRanges(
        sampleRate: Int,
        fftSize: Int,
        bucketCount: Int,
        freqMin: Float,
        freqMax: Float
    ) -> [BucketRange] {
        let binResolution = Float(sampleRate) / Float(fftSize)
        let ratio = pow(freqMax / freqMin, 1.0 / Float(bucketCount))
        let halfBins = fftSize / 2

        return (0 ..< bucketCount).map { i in
            let lowFreq = freqMin * pow(ratio, Float(i))
            let highFreq = freqMin * pow(ratio, Float(i + 1))
            let startBin = Int(ceil(lowFreq / binResolution))
            let endBin = Int(floor(highFreq / binResolution))
            let clampedStart = max(1, min(startBin, halfBins - 1))
            let clampedEnd = max(clampedStart, min(endBin, halfBins - 1))
            return BucketRange(start: clampedStart - 1, count: clampedEnd - clampedStart + 1)
        }
    }

    deinit {
        vDSP_destroy_fftsetup(fftSetup)
    }
}
