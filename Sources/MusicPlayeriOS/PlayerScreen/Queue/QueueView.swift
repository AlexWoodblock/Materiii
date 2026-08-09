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
            // have both outer and inner padding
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
        List {
            ForEach(viewModel.tracks) { track in
                HStack {
                    VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                        Text(track.title)
                            .font(.body)
                        Text(track.author)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if track.id == viewModel.currentTrack?.id {
                        AnimatedEqualizer(isPlaying: isPlaying)
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(
                        response: PlayerStyles.queueSpringResponse,
                        dampingFraction: PlayerStyles.queueSpringDamping
                    )) {
                        viewModel.currentTrack = track
                    }
                    onSelectTrack(track)
                }
                .moveDisabled(track.id == viewModel.currentTrack?.id)
            }
            .onMove { source, destination in
                viewModel.move(from: source, to: destination)
            }
        }
        .listStyle(.plain)
    }
}
