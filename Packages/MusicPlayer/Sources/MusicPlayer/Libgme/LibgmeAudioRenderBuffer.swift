import AVFoundation

enum LibgmeAudioRenderBufferError: Error {
    case missingInt16SampleBuffer
}

extension LibgmeAudioRenderBufferError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .missingInt16SampleBuffer:
            return "Int16 sample buffer is not available"
        }
    }
}

final class LibgmeAudioRenderBuffer {
    private static let outputChannelCount = 2
    private static let leftChannelIndex = 0
    private static let rightChannelIndex = 1

    private var int16Samples: [Int16]

    init(maximumFrameCount: AVAudioFrameCount) {
        self.int16Samples = [Int16](
            repeating: 0,
            count: Int(maximumFrameCount) * Self.outputChannelCount
        )
    }

    func hasCapacity(forFrameCount frameCount: Int) -> Bool {
        int16Samples.count >= frameCount * Self.outputChannelCount
    }

    func renderInt16Samples(
        frameCount: Int,
        render: (UnsafeMutablePointer<Int16>, Int32) throws -> Void
    ) throws {
        let sampleCount = frameCount * Self.outputChannelCount

        try int16Samples.withUnsafeMutableBufferPointer { samples in
            guard let baseAddress = samples.baseAddress else {
                throw LibgmeAudioRenderBufferError.missingInt16SampleBuffer
            }

            try render(baseAddress, Int32(sampleCount))
        }
    }

    func clearInt16Samples(frameCount: Int) {
        let sampleCount = frameCount * Self.outputChannelCount

        int16Samples.withUnsafeMutableBufferPointer { samples in
            samples.baseAddress?.initialize(repeating: 0, count: sampleCount)
        }
    }

    func copyInt16SamplesToFloat32(
        _ audioBufferList: UnsafeMutablePointer<AudioBufferList>,
        frameCount: Int
    ) {
        let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)

        guard buffers.count >= 2,
              let left = buffers[0].mData?.assumingMemoryBound(to: Float.self),
              let right = buffers[1].mData?.assumingMemoryBound(to: Float.self)
        else {
            return
        }

        for frame in 0..<frameCount {
            let sampleIndex = frame * Self.outputChannelCount
            left[frame] = Float(int16Samples[sampleIndex + Self.leftChannelIndex]) / Float(Int16.max)
            right[frame] = Float(int16Samples[sampleIndex + Self.rightChannelIndex]) / Float(Int16.max)
        }
    }

    func clearFloat32Buffers(
        _ audioBufferList: UnsafeMutablePointer<AudioBufferList>,
        frameCount: Int
    ) {
        let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)

        for buffer in buffers {
            guard let data = buffer.mData?.assumingMemoryBound(to: Float.self) else {
                continue
            }

            data.initialize(repeating: 0, count: frameCount)
        }
    }
}
