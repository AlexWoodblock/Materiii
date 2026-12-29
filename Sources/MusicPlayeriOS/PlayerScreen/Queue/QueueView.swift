import Core
import SwiftUI

struct QueueView: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    @State private var viewModel: QueueViewModel
    @State private var headerHeight: CGFloat = 0
    @State private var didInitialScroll = false

    let isPlaying: Bool
    let isLooping: Bool
    let currentTitle: String?
    let currentAuthor: String?
    let onSelectTrack: (QueueTrack) -> Void
    let onToggleLooping: () async -> Void
    let onDismiss: () -> Void

    init(
        viewModel: QueueViewModel,
        isPlaying: Bool,
        isLooping: Bool,
        currentTitle: String?,
        currentAuthor: String?,
        onSelectTrack: @escaping (QueueTrack) -> Void,
        onToggleLooping: @escaping () async -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.isPlaying = isPlaying
        self.isLooping = isLooping
        self.currentTitle = currentTitle
        self.currentAuthor = currentAuthor
        self.onSelectTrack = onSelectTrack
        self.onToggleLooping = onToggleLooping
        self.onDismiss = onDismiss
    }

    var body: some View {
        let originalIndices = Dictionary(
            uniqueKeysWithValues: viewModel.originalTracks
                .enumerated()
                .map { ($1.id, $0 + 1) }
        )
        ScrollViewReader { proxy in
            ZStack(alignment: .topLeading) {
                List {
                    ForEach(viewModel.visibleTracks) { track in
                        QueueTrackRow(
                            track: track,
                            index: originalIndices[track.id] ?? 0,
                            showsIndicator: track.id == viewModel.currentTrack?.id,
                            isPlaying: isPlaying
                        ) {
                            onSelectTrack(track)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.visible)
                        .listRowSeparatorTint(PlayerStyles.queueRowSeparatorTint)
                        .listRowInsets(EdgeInsets(
                            top: PlayerStyles.queueRowVerticalPadding,
                            leading: PlayerStyles.queueRowHorizontalPadding,
                            bottom: PlayerStyles.queueRowVerticalPadding,
                            trailing: PlayerStyles.queueRowHorizontalPadding
                        ))
                        .id(track.id)
                    }

                    QueueLoopIndicator()
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .id(QueueLoopIndicator.identifier)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .contentMargins(
                    .top,
                    headerHeight + PlayerStyles.queueListTopMargin,
                    for: .scrollContent
                )
                .mask(listFadeMask)

                header
                    .padding(.horizontal, PlayerStyles.pillEdgePadding)
                    .padding(.vertical, PlayerStyles.pillVerticalPadding)
                    .background(glassPillBackground())
                    .padding(.horizontal, PlayerStyles.pillEdgePadding)
                    .padding(.top, PlayerStyles.sheetTopPadding)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { newHeight in
                        headerHeight = newHeight
                    }
            }
            .ignoresSafeArea(edges: .bottom)
            .onAppear {
                scrollToCurrentTrack(proxy, animated: false)
            }
            .onChange(of: headerHeight) { _, newHeight in
                guard !didInitialScroll, newHeight > 0 else { return }
                didInitialScroll = true
                scrollToCurrentTrack(proxy, animated: false)
            }
            .onChange(of: viewModel.isShuffled) { _, _ in
                scrollToCurrentTrack(proxy, animated: true)
            }
        }
    }

    private func scrollToCurrentTrack(_ proxy: ScrollViewProxy, animated: Bool) {
        guard let currentTrackID = viewModel.currentTrack?.id else { return }
        DispatchQueue.main.async {
            if animated {
                withAnimation {
                    proxy.scrollTo(currentTrackID, anchor: .center)
                }
            } else {
                proxy.scrollTo(currentTrackID, anchor: .center)
            }
        }
    }

    private var listFadeMask: some View {
        let fadeHeight = PlayerStyles.queueHeaderFadeHeight
        let visibleStart = max(0, headerHeight - fadeHeight)
        return VStack(spacing: 0) {
            Color.clear
                .frame(height: visibleStart)
            LinearGradient(
                colors: [.clear, .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: fadeHeight)
            Color.black
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func glassPillBackground() -> some View {
        RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
            .fill(PlayerStyles.glassMaterial)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.sheetCornerRadius,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
                    .stroke(
                        PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                        lineWidth: PlayerStyles.strokeLineWidth
                    )
            )
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                Text(String(localized: .queueHeaderNowPlaying))
                    .font(.caption.bold())
                Text(currentTitle ?? "")
                    .font(.body)
                Text(currentAuthor ?? "")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(spacing: PlayerStyles.queueHeaderButtonSpacing) {
                Button {
                    Task { await onToggleLooping() }
                } label: {
                    Image(systemName: SystemImages.repeat)
                        .font(.system(size: PlayerStyles.queueHeaderButtonIconSize))
                        .foregroundStyle(isLooping ? accentColor : .secondary)
                }

                Button {
                    viewModel.toggleShuffle()
                } label: {
                    Image(systemName: SystemImages.shuffle)
                        .font(.system(size: PlayerStyles.queueHeaderButtonIconSize))
                        .foregroundStyle(viewModel.isShuffled ? accentColor : .secondary)
                }
            }
        }
    }
}

private struct QueueTrackRow: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    let track: QueueTrack
    let index: Int
    let showsIndicator: Bool
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                    Text(track.title)
                        .font(.body)
                    Text(track.author)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                ZStack(alignment: .trailing) {
                    if showsIndicator {
                        AnimatedEqualizer(isPlaying: isPlaying)
                            .font(.caption)
                            .foregroundStyle(accentColor)
                    } else {
                        Text(index, format: .number)
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: PlayerStyles.queueTrackIndexWidth, alignment: .trailing)
                .animation(nil, value: showsIndicator)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct QueueLoopIndicator: View {
    static let identifier = "queue-loop-indicator"

    var body: some View {
        HStack {
            Spacer()
            Image(systemName: SystemImages.repeat)
                .font(.system(size: PlayerStyles.queueLoopIndicatorSize))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.vertical, PlayerStyles.queueLoopIndicatorVerticalPadding)
    }
}
