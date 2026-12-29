import AVFoundation

enum AudioOutputError: Error {
    case invalidAudioFormat
}

extension AudioOutputError: LocalizedError {
    var errorDescription: String? {
        switch self {
        case .invalidAudioFormat:
            String(localized: .errorInvalidAudioFormat)
        }
    }
}

final class AudioOutput: @unchecked Sendable {
    private static let maximumFramesToRender: AVAudioFrameCount = 4096

    private let decoder: any AudioDecoder
    private let engine = AVAudioEngine()
    private let renderBuffer: AudioRenderBuffer
    private let sourceNode: AVAudioSourceNode
    private let format: AVAudioFormat
    private let accumulator: AudioSampleAccumulator

    init(decoder: any AudioDecoder, accumulator: AudioSampleAccumulator) throws {
        self.decoder = decoder
        self.accumulator = accumulator
        self.renderBuffer = AudioRenderBuffer(maximumFrameCount: Self.maximumFramesToRender)

        let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(decoder.sampleRate),
            channels: 2
        )
        guard let format else {
            throw AudioOutputError.invalidAudioFormat
        }
        self.format = format

        let renderBuffer = renderBuffer
        let accumulator = self.accumulator
        sourceNode = AVAudioSourceNode { _, _, frameCount, audioBufferList in
            guard renderBuffer.hasCapacity(forFrameCount: Int(frameCount)) else {
                renderBuffer.clearFloat32Buffers(audioBufferList, frameCount: Int(frameCount))
                return noErr
            }

            do {
                try renderBuffer.renderInt16Samples(frameCount: Int(frameCount)) { samples, sampleCount in
                    try decoder.render(into: samples, sampleCount: sampleCount)
                }
            } catch {
                renderBuffer.clearInt16Samples(frameCount: Int(frameCount))
            }

            renderBuffer.copyInt16SamplesToFloat32(audioBufferList, frameCount: Int(frameCount))

            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            if let left = buffers.first?.mData?.assumingMemoryBound(to: Float.self) {
                accumulator.write(samples: left, count: Int(frameCount))
            }

            return noErr
        }
        sourceNode.auAudioUnit.maximumFramesToRender = Self.maximumFramesToRender

        engine.attach(sourceNode)
        engine.connect(sourceNode, to: engine.mainMixerNode, format: format)
        engine.prepare()
    }

    func start() throws {
        guard !engine.isRunning else {
            return
        }

        try AudioSessionHelper.activatePlaybackSession()
        try engine.start()
        Task { @MainActor in
            await AudioSessionHelper.publish(
                metadata: decoder.metadata,
                fileExtension: decoder.path.pathExtension
            )
        }
    }

    func pause() {
        engine.pause()
    }
}
