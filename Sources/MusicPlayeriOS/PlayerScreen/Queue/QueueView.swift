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
            // have both outer and inner padding
            header
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)
                .background(glassPillBackground())
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)

            queueList
        }
        .padding(.top, 8)
    }

    private func glassPillBackground() -> some View {
        RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
            .fill(.ultraThinMaterial)
            .shadow(color: .black.opacity(PlayerStyles.shadowOpacity), radius: 4 * PlayerStyles.baseUnit, x: 0, y: PlayerStyles.baseUnit / 2)
            .overlay(
                RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
                    .stroke(.white.opacity(PlayerStyles.strokeOpacity), lineWidth: PlayerStyles.strokeLineWidth)
            )
    }

    private var header: some View {
        HStack(alignment: .center) {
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
                        AnimatedEqualizer()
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
                .moveDisabled(track.id == viewModel.currentTrack?.id)
            }
            .onMove { source, destination in
                viewModel.move(from: source, to: destination)
            }
        }
        .listStyle(.plain)
    }
}

// TODOWDB: extract into separate file
// TODOWDB: make sure it only animates when music is playing
private struct AnimatedEqualizer: View {
    @State private var heights: [CGFloat] = [0.3, 0.5, 0.7, 0.4, 0.6, 0.8]

    var body: some View {
        HStack(spacing: 1.5) {
            ForEach(0..<heights.count, id: \.self) { index in
                Rectangle()
                    .frame(width: 2, height: 8 * heights[index])
                    .clipShape(.rect(cornerRadius: 1))
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true).delay(0)) {
                heights[0] = 0.8
            }
            withAnimation(.easeInOut(duration: 0.3).repeatForever(autoreverses: true).delay(0.1)) {
                heights[1] = 0.3
            }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0.05)) {
                heights[2] = 1.0
            }
            withAnimation(.easeInOut(duration: 0.35).repeatForever(autoreverses: true).delay(0.2)) {
                heights[3] = 0.5
            }
            withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true).delay(0.15)) {
                heights[4] = 0.9
            }
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true).delay(0.25)) {
                heights[5] = 0.4
            }
        }
    }
}
