actor LibgmePlaybackController {
    private static let endMonitorInterval: Duration = .milliseconds(100)
    private static let durationMonitorInterval: Duration = .milliseconds(100)
    private static let frequencyAnalysisInterval: Duration = .milliseconds(33)

    let playbackStates: AsyncStream<MusicPlaybackState>
    let playbackDuration: AsyncStream<Duration>
    let optionsUpdates: AsyncStream<MusicPlayerOptions>
    private let playbackStateContinuation: AsyncStream<MusicPlaybackState>.Continuation
    private let playbackDurationContinuation: AsyncStream<Duration>.Continuation
    private let optionsContinuation: AsyncStream<MusicPlayerOptions>.Continuation

    private let decoder: LibgmeDecoder
    private let audioOutput: LibgmeAudioOutput
    private let analyzer: AudioAnalyzer
    private let accumulator: AudioSampleAccumulator
    private(set) var currentPlaybackState: MusicPlaybackState = .paused
    private(set) var currentDuration: Duration = .seconds(0)
    private(set) var options: MusicPlayerOptions = [.looping]
    
    // Ongoing playback monitors.
    private var endMonitorTask: Task<Void, Never>?
    private var durationMonitorTask: Task<Void, Never>?
    private var frequencyAnalysisTask: Task<Void, Never>?

    init(
        decoder: LibgmeDecoder,
        audioOutput: LibgmeAudioOutput,
        analyzer: AudioAnalyzer,
        accumulator: AudioSampleAccumulator
    ) {
        let (stateStream, stateContinuation) = AsyncStream<MusicPlaybackState>.makeStream()
        self.playbackStates = stateStream
        self.playbackStateContinuation = stateContinuation

        let (durationStream, durationContinuation) = AsyncStream<Duration>.makeStream()
        self.playbackDuration = durationStream
        self.playbackDurationContinuation = durationContinuation

        let (optionsStream, optionsContinuation) = AsyncStream<MusicPlayerOptions>.makeStream()
        self.optionsUpdates = optionsStream
        self.optionsContinuation = optionsContinuation

        self.decoder = decoder
        self.audioOutput = audioOutput
        self.analyzer = analyzer
        self.accumulator = accumulator
    }

    func readBuckets() -> [Float32] {
        analyzer.readBuckets()
    }

    func play() throws {
        guard currentPlaybackState != .playing else {
            return
        }

        if currentPlaybackState == .ended {
            try decoder.requestRestart()
        }

        try audioOutput.start()
        AudioSessionHelper.setupRemoteCommands(
            play: { [weak self] in
                Task { try? await self?.play() }
            },
            pause: { [weak self] in
                Task { await self?.pause() }
            }
        )
        updateState(.playing)
        startEndMonitorIfNeeded()
        startDurationMonitor()
        startFrequencyAnalysis()
    }

    func pause() {
        guard currentPlaybackState == .playing else {
            return
        }

        stopEndMonitor()
        stopDurationMonitor()
        stopFrequencyAnalysis()
        audioOutput.pause()
        updateState(.paused)
    }

    func set(options: MusicPlayerOptions) throws {
        self.options = options
        optionsContinuation.yield(options)

        switch currentPlaybackState {
        case .paused:
            try decoder.set(options: options)

        case .playing:
            stopDurationMonitor()
            stopEndMonitor()
            stopFrequencyAnalysis()
            do {
                try decoder.set(options: options)
                try audioOutput.start()
                updateState(.playing)
                startEndMonitorIfNeeded()
                startDurationMonitor()
                startFrequencyAnalysis()
            } catch {
                updateState(.paused)
                throw error
            }

        case .ended:
            try decoder.set(options: options)
        }
    }

    private func updateState(_ state: MusicPlaybackState) {
        guard self.currentPlaybackState != state else {
            return
        }

        self.currentPlaybackState = state
        playbackStateContinuation.yield(state)
    }

    private func startEndMonitorIfNeeded() {
        stopEndMonitor()

        guard !options.contains(.looping) else {
            return
        }

        endMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Self.durationMonitorInterval)
                } catch {
                    return
                }

                await self?.checkEndedPlayback()
            }
        }
    }

    private func stopEndMonitor() {
        endMonitorTask?.cancel()
        endMonitorTask = nil
    }

    private func startDurationMonitor() {
        stopDurationMonitor()

        durationMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Self.durationMonitorInterval)
                } catch {
                    return
                }

                await self?.checkPlaybackDuration()
            }
        }
    }

    private func stopDurationMonitor() {
        durationMonitorTask?.cancel()
        durationMonitorTask = nil
    }

    private func checkPlaybackDuration() async {
        guard currentPlaybackState == .playing else {
            return
        }
        
        let duration = decoder.currentPlaybackDuration()
        currentDuration = duration
        AudioSessionHelper.updateElapsedTime(duration)
        playbackDurationContinuation.yield(duration)
    }

    private func checkEndedPlayback() async {
        guard currentPlaybackState == .playing else {
            return
        }
        
        if decoder.hasReachedEnd() {
            audioOutput.pause()
            endMonitorTask = nil
            analyzer.reset()
            accumulator.reset()
            updateState(.ended)
            return
        }
    }

    private func startFrequencyAnalysis() {
        stopFrequencyAnalysis()

        frequencyAnalysisTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Self.frequencyAnalysisInterval)
                } catch {
                    return
                }

                await self?.runFrequencyAnalysis()
            }
        }
    }

    private func stopFrequencyAnalysis() {
        frequencyAnalysisTask?.cancel()
        frequencyAnalysisTask = nil
    }

    private func runFrequencyAnalysis() {
        guard currentPlaybackState == .playing else { return }
        analyzer.process(accumulator: accumulator)
    }
}
