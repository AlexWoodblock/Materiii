import SwiftUI

struct ContentView: View {
    let viewModel: PlayerViewModel

    private static let errorPlaceholderElapsed: TimeInterval = 0
    private static let errorPlaceholderTotal: TimeInterval = 1

    var body: some View {
        VStack(spacing: 20) {
            trackNameSection
            metadataSection
            progressSection
            navigationSection
        }
        .padding()
        .task {
            await viewModel.loadInitial()
        }
        .alert(
            "Error",
            isPresented: Binding(
                get: { viewModel.error != nil },
                set: { if !$0 { viewModel.dismissError() } }
            )
        ) {
            Button("OK") { viewModel.dismissError() }
        } message: {
            Text(viewModel.error ?? "")
        }
    }

    private var trackNameSection: some View {
        Text(viewModel.trackName)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }

    private var metadataSection: some View {
        VStack(spacing: 4) {
            if viewModel.hasLoadError {
                Text("Unknown").font(.title2).bold()
                Text("Unknown").font(.subheadline).foregroundStyle(.secondary)
                Text("Unknown").font(.subheadline).foregroundStyle(.secondary)
            } else {
                if let title = viewModel.metadata?.title {
                    Text(title).font(.title2).bold()
                }
                if let author = viewModel.metadata?.author {
                    Text(author).font(.subheadline).foregroundStyle(.secondary)
                }
                if let game = viewModel.metadata?.game {
                    Text(game).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var progressSection: some View {
        let elapsed = viewModel.hasLoadError ? Self.errorPlaceholderElapsed : viewModel.elapsedSeconds
        let total = viewModel.hasLoadError ? Self.errorPlaceholderTotal : viewModel.totalSeconds
        return VStack(spacing: 4) {
            ProgressView(value: total > 0 ? elapsed / total : 0)
                .tint(.accentColor)
            HStack {
                Text(formatted(elapsed))
                Spacer()
                Text(formatted(total))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var navigationSection: some View {
        HStack(spacing: 60) {
            Button {
                Task { await viewModel.previous() }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 28))
            }

            Button {
                Task { await viewModel.togglePlayPause() }
            } label: {
                Image(systemName: viewModel.playbackState == .playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 56))
                    .symbolRenderingMode(.hierarchical)
            }
            .disabled(viewModel.hasLoadError)

            Button {
                Task { await viewModel.toggleLooping() }
            } label: {
                Image(systemName: "repeat")
                    .font(.system(size: 28))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(viewModel.isLooping ? Color.accentColor : .secondary)
            }
            .disabled(viewModel.hasLoadError)

            Button {
                Task { await viewModel.next() }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 28))
            }
        }
    }

    private func formatted(_ interval: TimeInterval) -> String {
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}