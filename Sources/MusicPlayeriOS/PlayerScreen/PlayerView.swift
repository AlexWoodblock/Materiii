import Core
import MetadataDB
import SwiftUI

struct PlayerView: View {
    let viewModel: PlayerViewModel
    let metadataCache: MetadataCache

    @State private var showingQueue = false
    @State private var showingFileBrowser = false
    @State private var showingImportPicker = false
    @State private var chartOffset: CGFloat = 0
    @State private var displayedTrackID: URL?
    @State private var musicUIScale: CGFloat = 1
    @State private var hasObservedPlaybackState = false

    private var playbackBounceState: Int {
        switch viewModel.playbackState {
        case .playing:
            1
        case .paused:
            0
        case .ended:
            -1
        }
    }

    private var systemTitle: String {
        guard let system = viewModel.metadata?.system, !system.isEmpty else {
            return ""
        }
        return system
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let isLandscape = proxy.size.width > proxy.size.height
                ZStack {
                    WaterBackgroundView(
                        buckets: viewModel.frequencyBuckets,
                        isPlaying: viewModel.playbackState == .playing
                    )

                    if isLandscape {
                        landscapeLayout(in: proxy.size)
                    } else {
                        portraitLayout
                    }

                    ImportFlowView(showingPicker: $showingImportPicker)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .task(id: playbackBounceState) {
                guard hasObservedPlaybackState else {
                    hasObservedPlaybackState = true
                    return
                }
                guard playbackBounceState >= 0 else { return }

                withAnimation(.easeOut(duration: PlayerStyles.playbackBounceShrinkDuration)) {
                    musicUIScale = PlayerStyles.playbackBounceScale
                }
                do {
                    try await Task.sleep(for: .seconds(PlayerStyles.playbackBounceShrinkDuration))
                } catch {
                    return
                }
                withAnimation(.spring(
                    response: PlayerStyles.playbackBounceSpringResponse,
                    dampingFraction: PlayerStyles.playbackBounceSpringDamping
                )) {
                    musicUIScale = 1
                }
            }
            .task {
                await viewModel.loadInitial()
            }
            .alert(
                String(localized: .alertTitleError),
                isPresented: Binding(
                    get: { viewModel.error != nil },
                    set: {
                        if !$0 {
                            viewModel.dismissError()
                        }
                    }
                )
            ) {
                Button(String(localized: .alertButtonOk)) { viewModel.dismissError() }
            } message: {
                Text(viewModel.error ?? "")
            }
            .navigationTitle(systemTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingFileBrowser = true
                    } label: {
                        Image(systemName: SystemImages.musicNoteList)
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
        }
        .sheet(isPresented: $showingFileBrowser) {
            FileBrowserView(
                trackFactory: viewModel.trackFactory,
                metadataCache: metadataCache,
                onDismiss: { showingFileBrowser = false },
                onStartPlayback: { tracks, shuffle, startIndex, folderName in
                    viewModel.setCurrentFolder(folderName)
                    viewModel.queueViewModel.setInitialTracks(tracks)
                    if shuffle {
                        viewModel.queueViewModel.setShuffleEnabled(true)
                    }
                    let index = min(startIndex, tracks.count - 1)
                    Task { await viewModel.selectTrack(tracks[index]) }
                },
                onTracksDeleted: { urls in
                    await viewModel.removeTracks(urls)
                },
                onFolderRenamed: { oldName, newName, urlMapping in
                    await viewModel.renameFolder(from: oldName, to: newName, urlMapping: urlMapping)
                }
            )
            .presentationDetents([.fraction(PlayerStyles.fileBrowserDetentFraction)])
            .presentationCornerRadius(PlayerStyles.sheetCornerRadius)
        }
        .sheet(isPresented: $showingQueue) {
            QueueView(
                viewModel: viewModel.queueViewModel,
                isPlaying: viewModel.playbackState == .playing,
                currentTitle: viewModel.metadata?.title,
                currentAuthor: viewModel.metadata?.author,
                onSelectTrack: { track in
                    Task { await viewModel.selectTrack(track) }
                },
                onDismiss: { showingQueue = false }
            )
            .padding(.top, PlayerStyles.sheetTopPadding)
            .presentationDetents([.fraction(PlayerStyles.sheetDetentFraction)])
            .presentationCornerRadius(PlayerStyles.sheetCornerRadius)
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: PlayerStyles.interSectionSpacing) {
            Spacer()

            equalizerSection
                .padding(.horizontal, PlayerStyles.squarePadding)

            controls(isCompact: false)
        }
    }

    private func landscapeLayout(in size: CGSize) -> some View {
        let chartColumnWidth = min(size.height, size.width * PlayerStyles.landscapeChartMaxWidthFraction)
        return HStack(spacing: PlayerStyles.interSectionSpacing) {
            VStack(spacing: PlayerStyles.landscapeChartPillSpacing) {
                equalizerSection
                    .padding(.horizontal, PlayerStyles.landscapeChartHorizontalPadding)

                playerPill
            }
            .frame(width: chartColumnWidth)
            .frame(maxHeight: .infinity)

            controls(isCompact: true)
                .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var equalizerSection: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 60)) { _ in
                EqualizerView(
                    buckets: viewModel.frequencyBuckets,
                    isPlaying: viewModel.playbackState == .playing
                )
            }
            .scaleEffect(musicUIScale)
            .offset(x: chartOffset)

            Color.clear
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(DragGesture(minimumDistance: PlayerStyles.swipeTranslationThreshold)
                    .onEnded { value in
                        let velocity = abs(value.velocity.width)
                        let translation = value.translation.width
                        guard velocity >= PlayerStyles.swipeVelocityThreshold else { return }
                        if translation < 0 {
                            Task { await viewModel.next() }
                        } else {
                            Task { await viewModel.previous() }
                        }
                    })
        }
        .frame(maxWidth: .infinity)
        .layoutPriority(1)
        .task(id: viewModel.metadataTrackID) {
            let previousTrackID = displayedTrackID
            displayedTrackID = viewModel.metadataTrackID
            guard previousTrackID != nil,
                  previousTrackID != viewModel.metadataTrackID,
                  viewModel.metadataTrackID != nil
            else {
                chartOffset = 0
                return
            }

            let direction: CGFloat = viewModel.trackTransitionDirection == .forward ? -1 : 1
            withAnimation(.easeOut(duration: PlayerStyles.chartTransitionPushDuration)) {
                chartOffset = direction * PlayerStyles.chartTransitionOffset
            }
            do {
                try await Task.sleep(for: .seconds(PlayerStyles.chartTransitionPushDuration))
            } catch {
                return
            }
            withAnimation(.spring(
                response: PlayerStyles.chartTransitionSpringResponse,
                dampingFraction: PlayerStyles.chartTransitionSpringDamping
            )) {
                chartOffset = 0
            }
        }
    }

    private func controls(isCompact: Bool) -> some View {
        PlayerControls(
            showsTrackDetails: viewModel.canPlay,
            metadataTrackID: viewModel.metadataTrackID,
            trackTransitionDirection: viewModel.trackTransitionDirection,
            trackName: viewModel.trackName,
            fileName: viewModel.fileName,
            title: viewModel.metadata?.title,
            author: viewModel.metadata?.author,
            game: viewModel.metadata?.game,
            hasLoadError: viewModel.hasLoadError,
            isPlaying: viewModel.playbackState == .playing,
            isLooping: viewModel.isLooping,
            isShuffled: viewModel.queueViewModel.isShuffled,
            elapsedSeconds: viewModel.elapsedSeconds,
            totalSeconds: viewModel.totalSeconds,
            disabled: !viewModel.canPlay,
            isCompact: isCompact,
            showsPill: !isCompact,
            onPrevious: { await viewModel.previous() },
            onTogglePlayPause: { await viewModel.togglePlayPause() },
            onNext: { await viewModel.next() },
            onToggleLooping: { await viewModel.toggleLooping() },
            onToggleShuffle: { viewModel.toggleShuffle() },
            onShowQueue: { showingQueue = true },
            onSelectPlaylist: { showingFileBrowser = true },
            onAddTracks: { showingImportPicker = true }
        )
    }

    private var playerPill: some View {
        PlayerPill(
            isShuffled: viewModel.queueViewModel.isShuffled,
            isLooping: viewModel.isLooping,
            disabled: !viewModel.canPlay,
            hasLoadError: viewModel.hasLoadError,
            onShowQueue: { showingQueue = true },
            onToggleShuffle: { viewModel.toggleShuffle() },
            onToggleLooping: { await viewModel.toggleLooping() }
        )
    }
}
