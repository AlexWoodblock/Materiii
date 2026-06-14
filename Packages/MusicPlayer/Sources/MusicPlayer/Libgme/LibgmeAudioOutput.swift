import AVFoundation

enum AudioOutputError: Error {
    case invalidAudioFormat
}

final class LibgmeAudioOutput: @unchecked Sendable {
    private static let maximumFramesToRender: AVAudioFrameCount = 4_096

    private let decoder: LibgmeDecoder
    private let engine = AVAudioEngine()
    private let renderBuffer: LibgmeAudioRenderBuffer
    private let sourceNode: AVAudioSourceNode
    private let format: AVAudioFormat

    init(decoder: LibgmeDecoder) throws {
        self.decoder = decoder
        self.renderBuffer = LibgmeAudioRenderBuffer(
            maximumFrameCount: Self.maximumFramesToRender
        )
        
        let format = AVAudioFormat(
            standardFormatWithSampleRate: Double(decoder.sampleRate),
            channels: 2
        )
        guard let format else {
            throw AudioOutputError.invalidAudioFormat
        }
        self.format = format

        let renderBuffer = self.renderBuffer
        self.sourceNode = AVAudioSourceNode { _, _, frameCount, audioBufferList in
            decoder.renderFloat32(
                into: audioBufferList,
                frameCount: Int(frameCount),
                using: renderBuffer
            )
            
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
