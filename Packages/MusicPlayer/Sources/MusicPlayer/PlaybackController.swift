import Core
import Foundation

actor PlaybackController {
    private static let endMonitorInterval: Duration = .milliseconds(100)
    private static let durationMonitorInterval: Duration = .milliseconds(100)
    private static let frequencyAnalysisInterval: Duration = .milliseconds(16)
    private static let lowPowerFrequencyAnalysisInterval: Duration = .milliseconds(100)
    private static let secondsInAttosecond = 1e-18

    let playbackStates: AsyncStream<MusicPlaybackState>
    let playbackDuration: AsyncStream<Duration>
    let optionsUpdates: AsyncStream<MusicPlayerOptions>
    private let playbackStateContinuation: AsyncStream<MusicPlaybackState>.Continuation
    private let playbackDurationContinuation: AsyncStream<Duration>.Continuation
    private let optionsContinuation: AsyncStream<MusicPlayerOptions>.Continuation

    private let decoder: any AudioDecoder
    private let audioOutput: AudioOutput
    private let analyzer: AudioAnalyzer
    private let accumulator: AudioSampleAccumulator
    private(set) var currentPlaybackState: MusicPlaybackState = .paused
    private(set) var currentDuration: Duration = .seconds(0)
    private(set) var options: MusicPlayerOptions = [.looping]
    private(set) var playbackRate: Double = 1
    private var isReducedEnergyModeEnabled = false

    private var endMonitorTask: Task<Void, Never>?
    private var durationMonitorTask: Task<Void, Never>?
    private var frequencyAnalysisTask: Task<Void, Never>?

    init(
        decoder: any AudioDecoder,
        audioOutput: AudioOutput,
        analyzer: AudioAnalyzer,
        accumulator: AudioSampleAccumulator
    ) {
        let (stateStream, stateContinuation) = AsyncStream<MusicPlaybackState>.makeStream()
        playbackStates = stateStream
        playbackStateContinuation = stateContinuation

        let (durationStream, durationContinuation) = AsyncStream<Duration>.makeStream()
        playbackDuration = durationStream
        playbackDurationContinuation = durationContinuation

        let (optionsStream, optionsContinuation) = AsyncStream<MusicPlayerOptions>.makeStream()
        optionsUpdates = optionsStream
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

    func restart() throws {
        try decoder.requestRestart()
        analyzer.reset()
        accumulator.reset()
        currentDuration = .zero
        playbackDurationContinuation.yield(.zero)
        Task { @MainActor in
            AudioSessionHelper.updateElapsedTime(.zero)
        }
    }

    func set(options: MusicPlayerOptions) throws {
        self.options = options
        optionsContinuation.yield(options)

        switch currentPlaybackState {
        case .paused:
            try decoder.set(options: options)
            emitCurrentPlaybackDuration()

        case .playing:
            do {
                try decoder.set(options: options)
            } catch {
                stopEndMonitor()
                stopDurationMonitor()
                stopFrequencyAnalysis()
                audioOutput.pause()
                updateState(.paused)
                throw error
            }
            startEndMonitorIfNeeded()
            emitCurrentPlaybackDuration()

        case .ended:
            try decoder.set(options: options)
            emitCurrentPlaybackDuration()
        }
    }

    func setPlaybackRate(_ rate: Double) {
        let clampedRate = min(max(rate, AudioOutput.minimumPlaybackRate), AudioOutput.maximumPlaybackRate)
        guard playbackRate != clampedRate else {
            return
        }

        playbackRate = clampedRate
        audioOutput.setPlaybackRate(clampedRate)
    }

    func setReducedEnergyMode(_ enabled: Bool) {
        guard isReducedEnergyModeEnabled != enabled else {
            return
        }

        isReducedEnergyModeEnabled = enabled
        if currentPlaybackState == .playing {
            stopFrequencyAnalysis()
            startFrequencyAnalysis()
        }
    }

    private func updateState(_ state: MusicPlaybackState) {
        guard currentPlaybackState != state else {
            return
        }

        currentPlaybackState = state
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

        emitCurrentPlaybackDuration()
    }

    private func emitCurrentPlaybackDuration() {
        let rawDuration = decoder.currentPlaybackDuration()
        let duration = normalizedDuration(rawDuration)
        currentDuration = duration
        let totalDuration = decoder.metadata.duration
        Task { @MainActor in
            AudioSessionHelper.updateElapsedTime(duration)
            if let totalDuration, totalDuration >= MusicMetadata.minimumKnownDuration {
                AudioSessionHelper.updatePlaybackDuration(Self.seconds(from: totalDuration))
            }
        }
        playbackDurationContinuation.yield(duration)
    }

    private func normalizedDuration(_ rawDuration: Duration) -> Duration {
        guard options.contains(.looping),
              let totalDuration = decoder.metadata.duration,
              totalDuration >= MusicMetadata.minimumKnownDuration
        else {
            return rawDuration
        }

        let totalSeconds = Self.seconds(from: totalDuration)
        let rawSeconds = Self.seconds(from: rawDuration)
        return Duration.seconds(rawSeconds.truncatingRemainder(dividingBy: totalSeconds))
    }

    private static func seconds(from duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) * secondsInAttosecond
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
                    let interval = await self?.currentFrequencyAnalysisInterval()
                        ?? Self.frequencyAnalysisInterval
                    try await Task.sleep(for: interval)
                } catch {
                    return
                }

                await self?.runFrequencyAnalysis()
            }
        }
    }

    private func currentFrequencyAnalysisInterval() -> Duration {
        if isReducedEnergyModeEnabled || ProcessInfo.processInfo.isLowPowerModeEnabled {
            Self.lowPowerFrequencyAnalysisInterval
        } else {
            Self.frequencyAnalysisInterval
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
