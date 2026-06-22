import SwiftUI

struct QueueView: View {
    @State private var viewModel: QueueViewModel

    let currentTitle: String?
    let currentAuthor: String?
    let onSelectTrack: (QueueTrack) -> Void
    let onDismiss: () -> Void

    init(viewModel: QueueViewModel, currentTitle: String?, currentAuthor: String?, onSelectTrack: @escaping (QueueTrack) -> Void, onDismiss: @escaping () -> Void) {
        self.viewModel = viewModel
        self.currentTitle = currentTitle
        self.currentAuthor = currentAuthor
        self.onSelectTrack = onSelectTrack
        self.onDismiss = onDismiss
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PlayerStyles.interSectionSpacing) {
            header
            Divider()
            queueList
        }
        .padding(.top)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                Text(String(localized: "Now playing"))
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
                Image(systemName: "shuffle")
                    .font(.title3)
                    .foregroundStyle(viewModel.isShuffled ? Color.accentColor : .secondary)
            }
        }
        .padding(.horizontal)
    }

    private var queueList: some View {
        List {
            ForEach(viewModel.tracks2) { track in
                HStack {
                    VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                        Text(track.title)
                            .font(.body)
                        Text(track.author)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if track.id == viewModel.currentTrackID {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.caption)
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                        viewModel.currentTrack = track
                    }
                    onSelectTrack(track)
                }
            }
            .onMove { source, destination in
                viewModel.move(from: source, to: destination)
            }
        }
        .listStyle(.plain)
    }
}
