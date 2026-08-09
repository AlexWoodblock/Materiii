import Core
import SwiftUI

struct QueueView: View {
    @State private var viewModel: QueueViewModel

    let isPlaying: Bool
    let currentTitle: String?
    let currentAuthor: String?
    let onSelectTrack: (QueueTrack) -> Void
    let onDismiss: () -> Void

    init(
        viewModel: QueueViewModel,
        isPlaying: Bool,
        currentTitle: String?,
        currentAuthor: String?,
        onSelectTrack: @escaping (QueueTrack) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.isPlaying = isPlaying
        self.currentTitle = currentTitle
        self.currentAuthor = currentAuthor
        self.onSelectTrack = onSelectTrack
        self.onDismiss = onDismiss
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PlayerStyles.interSectionSpacing) {
            header
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)
                .background(glassPillBackground())
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)

            queueList
        }
        .padding(.top, PlayerStyles.sheetTopPadding)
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
            .overlay(RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
                .stroke(
                    PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                    lineWidth: PlayerStyles.strokeLineWidth
                ))
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                Text(String(localized: "queue.header.nowPlaying"))
                    .font(.caption.bold())
                Text(currentTitle ?? "")
                    .font(.body)
                Text(currentAuthor ?? "")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                viewModel.toggleShuffle()
            } label: {
                Image(systemName: SystemImages.shuffle)
                    .font(.title3)
                    .foregroundStyle(viewModel.isShuffled ? Color.accentColor : .secondary)
            }
        }
    }

    private var queueList: some View {
        ScrollViewReader { proxy in
            List {
                ForEach(viewModel.displayItems) { item in
                    switch item {
                    case .separator:
                        separatorRow
                            .listRowSeparator(.hidden)
                    case let .track(track, cycle, _):
                        trackRow(track, cycle: cycle)
                    }
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .onAppear {
                scrollToCurrentTrack(proxy)
            }
            .onChange(of: viewModel.currentTrack?.id) { _, _ in
                withAnimation {
                    scrollToCurrentTrack(proxy)
                }
            }
            .onChange(of: viewModel.isShuffled) { _, _ in
                scrollToCurrentTrack(proxy)
            }
        }
    }

    private func scrollToCurrentTrack(_ proxy: ScrollViewProxy) {
        guard let index = viewModel.currentTrackScrollIndex else { return }
        proxy.scrollTo("track-0-\(index)", anchor: .top)
    }

    private var separatorRow: some View {
        HStack(spacing: PlayerStyles.baseUnit) {
            VStack { Divider() }
            Image(systemName: SystemImages.repeat)
                .font(.caption)
                .foregroundStyle(.secondary)
            VStack { Divider() }
        }
        .padding(.vertical, PlayerStyles.baseUnit)
    }

    private func trackRow(_ track: QueueTrack, cycle: Int) -> some View {
        Button {
            withAnimation(.spring(
                response: PlayerStyles.queueSpringResponse,
                dampingFraction: PlayerStyles.queueSpringDamping
            )) {
                viewModel.currentTrack = track
            }
            onSelectTrack(track)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                    Text(track.title)
                        .font(.body)
                    Text(track.author)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if cycle == 0, track.id == viewModel.currentTrack?.id {
                    AnimatedEqualizer(isPlaying: isPlaying)
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TrackRowButtonStyle())
    }
}

private struct TrackRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: PlayerStyles.baseUnit / 2)
                    .fill(configuration.isPressed ? Color.gray.opacity(0.15) : .clear)
            )
    }
}
