import SwiftUI

struct PlayerView: View {
    let viewModel: PlayerViewModel

    private static let errorPlaceholderElapsed: TimeInterval = 0
    private static let errorPlaceholderTotal: TimeInterval = 1
    private static let baseUnit: CGFloat = 4
    private static let interSectionSpacing: CGFloat = 5 * Self.baseUnit
    private static let innerSectionSpacing: CGFloat = Self.baseUnit
    private static let glassButtonSpacing: CGFloat = 15 * Self.baseUnit
    private static let glassRadiusSmall: CGFloat = 12 * Self.baseUnit
    private static let glassRadiusLarge: CGFloat = 20 * Self.baseUnit
    private static let smallIconSize: CGFloat = 7 * Self.baseUnit
    private static let largeIconSize: CGFloat = 14 * Self.baseUnit
    private static let smallerIconSize: CGFloat = 5 * Self.baseUnit
    private static let squarePadding: CGFloat = 10 * Self.baseUnit
    private static let disabledOpacity: Double = 0.5
    private static let bottomRowVerticalSpacing: CGFloat = 10 * Self.baseUnit
    private static let pillHorizontalPadding: CGFloat = 8 * Self.baseUnit

    var body: some View {
        VStack(spacing: Self.interSectionSpacing) {
            Spacer()

            Rectangle()
                .fill(.red)
                .aspectRatio(1, contentMode: .fit)
                .padding(.horizontal, Self.squarePadding)

            Spacer()

            VStack(spacing: Self.interSectionSpacing) {
                trackNameSection
                metadataSection
                progressSection

                VStack(spacing: Self.bottomRowVerticalSpacing) {
                    HStack(spacing: Self.glassButtonSpacing) {
                        Button {
                            Task { await viewModel.previous() }
                        } label: {
                            Image(systemName: "backward.fill")
                                .font(.system(size: Self.smallIconSize))
                                .foregroundStyle(.primary)
                                .background(glassBackground(size: Self.glassRadiusSmall))
                        }

                        Button {
                            Task { await viewModel.togglePlayPause() }
                        } label: {
                            Image(systemName: viewModel.playbackState == .playing ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: Self.largeIconSize))
                                .foregroundStyle(.primary)
                                .background(glassBackground(size: Self.glassRadiusLarge))
                        }
                        .disabled(viewModel.hasLoadError)
                        .opacity(viewModel.hasLoadError ? Self.disabledOpacity : 1)

                        Button {
                            Task { await viewModel.next() }
                        } label: {
                            Image(systemName: "forward.fill")
                                .font(.system(size: Self.smallIconSize))
                                .foregroundStyle(.primary)
                                .background(glassBackground(size: Self.glassRadiusSmall))
                        }
                    }

                    HStack {
                        Spacer()

                        HStack(spacing: Self.pillHorizontalPadding) {
                            Button {

                            } label: {
                                Image(systemName: "list.bullet")
                                    .font(.system(size: Self.smallerIconSize))
                                    .foregroundStyle(.secondary)
                            }

                            Button {
                                Task { await viewModel.toggleLooping() }
                            } label: {
                                Image(systemName: "repeat")
                                    .font(.system(size: Self.smallerIconSize))
                                    .foregroundStyle(viewModel.isLooping ? Color.accentColor : .secondary)
                            }
                            .disabled(viewModel.hasLoadError)
                            .opacity(viewModel.hasLoadError ? Self.disabledOpacity : 1)
                        }
                        .padding(.horizontal, Self.pillHorizontalPadding)
                        .padding(.vertical, Self.innerSectionSpacing)
                        .background(glassPillBackground())

                        Spacer()
                    }
                }
            }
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

    private func glassBackground(size: CGFloat) -> some View {
        Circle()
            .fill(.ultraThinMaterial)
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.15), radius: Self.baseUnit, x: 0, y: Self.baseUnit / 2)
            .overlay(
                Circle()
                    .stroke(.white.opacity(0.3), lineWidth: 1)
            )
    }

    private func glassPillBackground() -> some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .shadow(color: .black.opacity(0.15), radius: Self.baseUnit, x: 0, y: Self.baseUnit / 2)
            .overlay(
                Capsule()
                    .stroke(.white.opacity(0.3), lineWidth: 1)
            )
    }

    private var trackNameSection: some View {
        Text(viewModel.trackName)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
    }

    private var metadataSection: some View {
        VStack(spacing: Self.innerSectionSpacing) {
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
        return VStack(spacing: Self.innerSectionSpacing) {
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

    private func formatted(_ interval: TimeInterval) -> String {
        let minutes = Int(interval) / 60
        let seconds = Int(interval) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}
