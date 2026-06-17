import AVFoundation

final class LibpsfAudioOutput: @unchecked Sendable {
    private static let maximumFramesToRender: AVAudioFrameCount = 4_096

    private let decoder: LibpsfDecoder
    private let engine = AVAudioEngine()
    private let renderBuffer: LibpsfAudioRenderBuffer
    private let sourceNode: AVAudioSourceNode
    private let format: AVAudioFormat
    private let accumulator: AudioSampleAccumulator

    init(decoder: LibpsfDecoder, accumulator: AudioSampleAccumulator) throws {
        self.decoder = decoder
        self.accumulator = accumulator
        self.renderBuffer = LibpsfAudioRenderBuffer(maximumFrameCount: Self.maximumFramesToRender)

        let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(LibpsfDecoder.sampleRate),
            channels: 2
        )
        guard let format else {
            throw AudioOutputError.invalidAudioFormat
        }
        self.format = format

        let renderBuffer = self.renderBuffer
        let accumulator = self.accumulator
        self.sourceNode = AVAudioSourceNode { _, _, frameCount, audioBufferList in
            decoder.renderFloat32(
                into: audioBufferList,
                frameCount: Int(frameCount),
                using: renderBuffer
            )

            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            if let left = buffers.first?.mData?.assumingMemoryBound(to: Float.self) {
                accumulator.write(samples: left, count: Int(frameCount))
            }

            return noErr
        }
        self.sourceNode.auAudioUnit.maximumFramesToRender = Self.maximumFramesToRender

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
        AudioSessionHelper.publish(metadata: decoder.metadata)
    }

    func pause() {
        engine.pause()
    }
}