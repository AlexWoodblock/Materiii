import Core
import Importing
import MetadataDB
import SwiftUI
import UIKit

struct PlayerView: View {
    let viewModel: PlayerViewModel
    let metadataCache: MetadataCache
    let libraryIndexer: MusicLibraryIndexer

    @Environment(ImportViewModel.self)
    private var importViewModel

    @AppStorage(AppTheme.storageKey)
    private var themeRawValue = AppTheme.system.rawValue

    @AppStorage(VisualizationStyle.storageKey)
    private var visualizationStyleRawValue = VisualizationStyle.histogramWithBackground.rawValue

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

    private var systemAccentColor: Color {
        Color(
            systemAccent: SystemAccentPalette.color(
                forSystem: viewModel.metadata?.system,
                fileExtension: viewModel.metadataTrackID?.pathExtension ?? ""
            )
        )
    }

    private var visualizationStyle: VisualizationStyle {
        VisualizationStyle(rawValue: visualizationStyleRawValue) ?? .histogramWithBackground
    }

    private var isImporting: Bool {
        if case .importing = importViewModel.state {
            return true
        }
        return false
    }

    private var isPlaybackVisualsSlowedDown: Bool {
        showingQueue || showingFileBrowser
    }

    private var importProgress: Double {
        if case let .importing(progress, _) = importViewModel.state {
            return progress
        }
        return 0
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let isLandscape = proxy.size.width > proxy.size.height
                ZStack {
                    PlayerWaterBackground(
                        viewModel: viewModel,
                        isSlowedDown: isPlaybackVisualsSlowedDown,
                        showsWaves: visualizationStyle.showsBackgroundWaves
                    )

                    PlayerStyles.overlayColor
                        .opacity(isImporting ? ImportStyles.overlayOpacity : 0)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .animation(
                            .easeInOut(duration: ImportStyles.overlayFadeDuration),
                            value: isImporting
                        )

                    Group {
                        if isLandscape {
                            landscapeLayout(in: proxy.size)
                        } else {
                            portraitLayout
                        }
                    }
                    .scaleEffect(isImporting ? ImportStyles.contentScale : 1)
                    .animation(
                        .spring(
                            response: ImportStyles.scaleAnimationResponse,
                            dampingFraction: ImportStyles.scaleAnimationDamping
                        ),
                        value: isImporting
                    )
                    .allowsHitTesting(!isImporting)

                    if isImporting {
                        PlayerStyles.overlayColor.opacity(ImportStyles.touchBlockerOpacity)
                            .contentShape(Rectangle())
                            .ignoresSafeArea()
                            .onTapGesture {}
                            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in })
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
                await viewModel.setReducedEnergyMode(visualizationStyle.usesReducedEnergy)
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
                            .foregroundStyle(systemAccentColor)
                    }
                    .disabled(isImporting)
                    .opacity(isImporting ? ImportStyles.contentDimmedOpacity : 1)
                }
            }
        }
        .sheet(isPresented: $showingFileBrowser) {
            FileBrowserView(
                trackFactory: viewModel.trackFactory,
                metadataCache: metadataCache,
                onDismiss: { showingFileBrowser = false },
                onStartPlayback: { tracks, shuffle, startIndex, folderName in
                    await viewModel.startPlayback(
                        tracks: tracks,
                        shuffle: shuffle,
                        startIndex: startIndex,
                        folderName: folderName
                    )
                },
                onTracksDeleted: { urls in
                    await viewModel.removeTracks(urls)
                },
                onFolderRenamed: { oldName, newName, urlMapping in
                    await viewModel.renameFolder(from: oldName, to: newName, urlMapping: urlMapping)
                }
            )
            .presentationDetents([.fraction(PlayerStyles.fileBrowserDetentFraction)])
            .presentationCornerRadius(PlayerStyles.bottomSheetCornerRadius)
        }
        .sheet(isPresented: $showingQueue) {
            QueueView(
                viewModel: viewModel.queueViewModel,
                isPlaying: viewModel.playbackState == .playing,
                isLooping: viewModel.isLooping,
                currentTitle: viewModel.metadata?.title,
                currentAuthor: viewModel.metadata?.author,
                onSelectTrack: { track in
                    Task { await viewModel.selectTrack(track) }
                },
                onToggleLooping: { await viewModel.toggleLooping() },
                onDismiss: { showingQueue = false }
            )
            .presentationDetents([.fraction(PlayerStyles.sheetDetentFraction)])
            .presentationCornerRadius(PlayerStyles.bottomSheetCornerRadius)
        }
        .onAppear {
            applyTheme()
        }
        .onChange(of: themeRawValue) { _, _ in
            applyTheme()
        }
        .onChange(of: visualizationStyleRawValue) { _, _ in
            Task { await viewModel.setReducedEnergyMode(visualizationStyle.usesReducedEnergy) }
        }
        .onChange(of: isPlaybackVisualsSlowedDown) { _, isSlowedDown in
            viewModel.setVisualizationSlowedDown(isSlowedDown)
        }
        .tint(systemAccentColor)
        .environment(\.playerAccentColor, systemAccentColor)
        .animation(
            .easeInOut(duration: PlayerStyles.accentColorTransitionDuration),
            value: systemAccentColor
        )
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
            TimelineView(
                .animation(
                    minimumInterval: isPlaybackVisualsSlowedDown
                        ? PlayerStyles.slowedEqualizerFrameInterval
                        : PlayerStyles.equalizerFrameInterval
                )
            ) { _ in
                PlayerEqualizerContent(viewModel: viewModel)
                    .opacity(isImporting ? ImportStyles.contentDimmedOpacity : 1)
                    .animation(.easeInOut(duration: ImportStyles.contentFadeDuration), value: isImporting)
                    .overlay {
                        if isImporting {
                            importProgressRing
                                .transition(.opacity)
                        }
                    }
            }
            .scaleEffect(musicUIScale)
            .offset(x: chartOffset)

            Color.clear
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(
                    DragGesture(minimumDistance: PlayerStyles.swipeTranslationThreshold)
                        .onEnded { value in
                            handleSwipe(value)
                        }
                )
        }
        .frame(maxWidth: .infinity)
        .layoutPriority(1)
        .debugMenu(
            importViewModel: importViewModel,
            playerViewModel: viewModel,
            libraryIndexer: libraryIndexer
        )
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

    private func handleSwipe(_ value: DragGesture.Value) {
        let horizontalVelocity = abs(value.velocity.width)
        let verticalVelocity = abs(value.velocity.height)
        guard max(horizontalVelocity, verticalVelocity) >= PlayerStyles.swipeVelocityThreshold else {
            return
        }

        if verticalVelocity > horizontalVelocity {
            guard value.translation.height < 0 else { return }
            showingFileBrowser = true
            return
        }

        guard horizontalVelocity > 0,
              verticalVelocity <= horizontalVelocity * PlayerStyles.swipeMaxHorizontalSlope
        else { return }

        if value.translation.width < 0 {
            Task { await viewModel.next() }
        } else {
            Task { await viewModel.previous() }
        }
    }

    private func applyTheme() {
        let style = (AppTheme(rawValue: themeRawValue) ?? .system).userInterfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }

    private func controls(isCompact: Bool) -> some View {
        PlayerControlsContainer(
            viewModel: viewModel,
            isCompact: isCompact,
            isImporting: isImporting,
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
        .opacity(isImporting ? ImportStyles.contentDimmedOpacity : 1)
        .animation(.easeInOut(duration: ImportStyles.contentFadeDuration), value: isImporting)
    }

    private var importProgressRing: some View {
        let progress = min(max(importProgress, 0), 1)
        let inset = ImportStyles.progressRingLineWidth / 2
        let cornerRadius = EqualizerViewStyles.glassCornerRadius - inset
        let darkerAccentColor = systemAccentColor.mix(
            with: .black,
            by: ImportStyles.progressRingGradientDarkenAmount
        )
        let lighterAccentColor = systemAccentColor.mix(
            with: .white,
            by: ImportStyles.progressRingGradientLightenAmount
        )
        return ImportProgressRingView(
            progress: progress,
            lineWidth: ImportStyles.progressRingLineWidth,
            cornerRadius: cornerRadius,
            gapFraction: ImportStyles.progressRingTopGapFraction,
            startColor: darkerAccentColor,
            endColor: lighterAccentColor,
            glowColor: systemAccentColor.opacity(ImportStyles.progressRingGlowOpacity),
            glowRadius: ImportStyles.progressRingGlowRadius
        )
        .animation(.linear(duration: ImportStyles.progressRingAnimationDuration), value: progress)
        .allowsHitTesting(false)
    }
}

private struct PlayerControlsContainer: View {
    let viewModel: PlayerViewModel
    let isCompact: Bool
    let isImporting: Bool
    let onShowQueue: () -> Void
    let onSelectPlaylist: () -> Void
    let onAddTracks: () -> Void

    var body: some View {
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
            onShowQueue: onShowQueue,
            onSelectPlaylist: onSelectPlaylist,
            onAddTracks: onAddTracks
        )
        .opacity(isImporting ? ImportStyles.contentDimmedOpacity : 1)
        .animation(.easeInOut(duration: ImportStyles.contentFadeDuration), value: isImporting)
    }
}

private struct PlayerWaterBackground: View {
    let viewModel: PlayerViewModel
    let isSlowedDown: Bool
    let showsWaves: Bool

    var body: some View {
        WaterBackgroundView(
            buckets: viewModel.frequencyBuckets,
            isPlaying: viewModel.playbackState == .playing,
            isSlowedDown: isSlowedDown,
            showsWaves: showsWaves
        )
    }
}

private struct PlayerEqualizerContent: View {
    let viewModel: PlayerViewModel

    var body: some View {
        EqualizerView(
            buckets: viewModel.frequencyBuckets,
            isPlaying: viewModel.playbackState == .playing
        )
    }
}

private struct ImportProgressRingView: View, Animatable {
    private static let curveSubdivisions = 64
    private static let sampleSpacingLineWidthMultiplier: CGFloat = 0.25
    private static let chunkLengthLineWidthMultiplier: CGFloat = 1.5

    var progress: Double
    let lineWidth: CGFloat
    let cornerRadius: CGFloat
    let gapFraction: CGFloat
    let startColor: Color
    let endColor: Color
    let glowColor: Color
    let glowRadius: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let clampedProgress = min(max(progress, 0), 1)
            guard clampedProgress > 0 else { return }

            let inset = lineWidth / 2
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: inset, dy: inset)
            let shape = ImportProgressRingShape(cornerRadius: cornerRadius, gapFraction: gapFraction)
            let points = Self.points(for: shape.path(in: rect))
            let cumulativeLengths = Self.cumulativeLengths(for: points)
            guard let totalLength = cumulativeLengths.last, totalLength > 0 else { return }

            let targetLength = totalLength * clampedProgress
            let chunkLength = max(lineWidth * Self.chunkLengthLineWidthMultiplier, 1)
            let sampleSpacing = max(lineWidth * Self.sampleSpacingLineWidthMultiplier, 1)
            var chunkStart: CGFloat = 0

            while chunkStart < targetLength {
                let chunkEnd = min(chunkStart + chunkLength, targetLength)
                guard let startPoint = Self.point(
                    at: chunkStart,
                    points: points,
                    cumulativeLengths: cumulativeLengths
                ) else {
                    break
                }

                var chunkPath = Path()
                chunkPath.move(to: startPoint)
                var sampleLength = chunkStart + sampleSpacing
                while sampleLength < chunkEnd {
                    if let samplePoint = Self.point(
                        at: sampleLength,
                        points: points,
                        cumulativeLengths: cumulativeLengths
                    ) {
                        chunkPath.addLine(to: samplePoint)
                    }
                    sampleLength += sampleSpacing
                }
                if let endPoint = Self.point(at: chunkEnd, points: points, cumulativeLengths: cumulativeLengths) {
                    chunkPath.addLine(to: endPoint)
                }

                let colorProgress = ((chunkStart + chunkEnd) / 2) / totalLength
                let color = startColor.mix(with: endColor, by: colorProgress)
                context.stroke(
                    chunkPath,
                    with: .color(color),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                )

                chunkStart = chunkEnd
            }
        }
        .shadow(color: glowColor, radius: glowRadius)
    }

    private static func points(for path: Path) -> [CGPoint] {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var start = CGPoint.zero

        path.cgPath.applyWithBlock { elementPointer in
            let element = elementPointer.pointee
            switch element.type {
            case .moveToPoint:
                current = element.points[0]
                start = current
                points.append(current)
            case .addLineToPoint:
                current = element.points[0]
                points.append(current)
            case .addQuadCurveToPoint:
                let control = element.points[0]
                let end = element.points[1]
                let origin = current
                for index in 1 ... curveSubdivisions {
                    let t = CGFloat(index) / CGFloat(curveSubdivisions)
                    let inverseT = 1 - t
                    let x = inverseT * inverseT * origin.x
                        + 2 * inverseT * t * control.x
                        + t * t * end.x
                    let y = inverseT * inverseT * origin.y
                        + 2 * inverseT * t * control.y
                        + t * t * end.y
                    points.append(CGPoint(x: x, y: y))
                }
                current = end
            case .addCurveToPoint:
                let control1 = element.points[0]
                let control2 = element.points[1]
                let end = element.points[2]
                let origin = current
                for index in 1 ... curveSubdivisions {
                    let t = CGFloat(index) / CGFloat(curveSubdivisions)
                    let inverseT = 1 - t
                    let x = inverseT * inverseT * inverseT * origin.x
                        + 3 * inverseT * inverseT * t * control1.x
                        + 3 * inverseT * t * t * control2.x
                        + t * t * t * end.x
                    let y = inverseT * inverseT * inverseT * origin.y
                        + 3 * inverseT * inverseT * t * control1.y
                        + 3 * inverseT * t * t * control2.y
                        + t * t * t * end.y
                    points.append(CGPoint(x: x, y: y))
                }
                current = end
            case .closeSubpath:
                if current != start {
                    points.append(start)
                }
                current = start
            @unknown default:
                break
            }
        }

        return points
    }

    private static func cumulativeLengths(for points: [CGPoint]) -> [CGFloat] {
        guard !points.isEmpty else { return [] }
        var lengths: [CGFloat] = [0]
        lengths.reserveCapacity(points.count)
        for index in 1 ..< points.count {
            let dx = points[index].x - points[index - 1].x
            let dy = points[index].y - points[index - 1].y
            lengths.append((lengths.last ?? 0) + hypot(dx, dy))
        }
        return lengths
    }

    private static func point(
        at distance: CGFloat,
        points: [CGPoint],
        cumulativeLengths: [CGFloat]
    ) -> CGPoint? {
        guard points.count >= 2, cumulativeLengths.count == points.count else {
            return nil
        }
        if distance <= 0 {
            return points[0]
        }
        guard let total = cumulativeLengths.last, distance < total else {
            return points[points.count - 1]
        }

        var low = 0
        var high = cumulativeLengths.count - 1
        while low + 1 < high {
            let middle = (low + high) / 2
            if cumulativeLengths[middle] <= distance {
                low = middle
            } else {
                high = middle
            }
        }

        let segmentLength = cumulativeLengths[high] - cumulativeLengths[low]
        guard segmentLength > 0 else {
            return points[low]
        }
        let fraction = (distance - cumulativeLengths[low]) / segmentLength
        let start = points[low]
        let end = points[high]
        return CGPoint(
            x: start.x + (end.x - start.x) * fraction,
            y: start.y + (end.y - start.y) * fraction
        )
    }
}

private struct ImportProgressRingShape: Shape {
    let cornerRadius: CGFloat
    let gapFraction: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius, min(rect.width, rect.height) / 2)
        let maximumGap = max(0, rect.width / 2 - radius)
        let gap = min(rect.width * gapFraction, maximumGap)
        let startPoint = CGPoint(x: rect.midX - gap, y: rect.minY)
        let endPoint = CGPoint(x: rect.midX + gap, y: rect.minY)

        var path = Path()
        path.move(to: startPoint)
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.minY))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.minY + radius),
            radius: radius,
            startAngle: .degrees(270),
            endAngle: .degrees(180),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
        path.addArc(
            center: CGPoint(x: rect.minX + radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.maxY - radius),
            radius: radius,
            startAngle: .degrees(90),
            endAngle: .degrees(0),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + radius))
        path.addArc(
            center: CGPoint(x: rect.maxX - radius, y: rect.minY + radius),
            radius: radius,
            startAngle: .degrees(0),
            endAngle: .degrees(-90),
            clockwise: true
        )
        path.addLine(to: endPoint)
        return path
    }
}
