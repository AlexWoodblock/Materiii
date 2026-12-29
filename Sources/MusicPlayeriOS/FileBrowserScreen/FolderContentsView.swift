import Core
import SwiftUI

struct FolderContentsView: View {
    let viewModel: FileBrowserViewModel
    let folderName: String
    let onDismiss: () -> Void

    @State private var searchText = ""

    @Environment(\.playerAccentColor)
    private var accentColor

    private var filteredTrackURLs: [URL] {
        let trackURLs = viewModel.tracks(for: folderName)
        guard !searchText.isEmpty else { return trackURLs }
        let metadata = viewModel.metadata(for: folderName)
        return trackURLs.filter { url in
            if url.lastPathComponent.localizedCaseInsensitiveContains(searchText) {
                return true
            }
            if let meta = metadata[url] {
                if let title = meta.title, title.localizedCaseInsensitiveContains(searchText) {
                    return true
                }
                if let author = meta.author, author.localizedCaseInsensitiveContains(searchText) {
                    return true
                }
            }
            return false
        }
    }

    var body: some View {
        let trackURLs = viewModel.tracks(for: folderName)
        let metadata = viewModel.metadata(for: folderName)
        let trackNumbers = Dictionary(
            uniqueKeysWithValues: trackURLs
                .enumerated()
                .map { ($1, $0 + 1) }
        )

        return VStack {
            if trackURLs.isEmpty {
                ContentUnavailableView(
                    String(localized: .filebrowserEmptyFolder),
                    systemImage: SystemImages.musicNote,
                    description: Text(String(localized: .filebrowserEmptyFolderDescription))
                )
            } else if filteredTrackURLs.isEmpty {
                ContentUnavailableView(
                    String(localized: .filebrowserSearchNoResults),
                    systemImage: SystemImages.magnifyingglass,
                    description: Text(String(localized: .filebrowserSearchNoResultsDescription))
                )
            } else {
                List {
                    Button {
                        Task { await viewModel.playAll(in: folderName)
                            onDismiss()
                        }
                    } label: {
                        Label(String(localized: .filebrowserPlayAll), systemImage: SystemImages.playCircle)
                            .foregroundStyle(accentColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowSeparatorTint(FileBrowserStyles.rowSeparatorTint)

                    Button {
                        Task { await viewModel.shuffleAll(in: folderName)
                            onDismiss()
                        }
                    } label: {
                        Label(String(localized: .filebrowserShuffleAll), systemImage: SystemImages.shuffle)
                            .foregroundStyle(accentColor)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowSeparatorTint(FileBrowserStyles.rowSeparatorTint)

                    ForEach(filteredTrackURLs, id: \.self) { url in
                        let meta = metadata[url]
                        let trackNumber = trackNumbers[url] ?? 0
                        Button {
                            Task { await viewModel.play(trackAt: url, in: folderName)
                                onDismiss()
                            }
                        } label: {
                            HStack {
                                Image(systemName: SystemImages.musicNote)
                                    .frame(width: FileBrowserStyles.fileIconSize)
                                    .foregroundStyle(accentColor)
                                VStack(alignment: .leading) {
                                    Text(meta?.title ?? url.deletingPathExtension().lastPathComponent)
                                    if let author = meta?.author, !author.isEmpty {
                                        Text(author)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer(minLength: 0)
                                Text(trackNumber, format: .number)
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: FileBrowserStyles.trackIndexWidth, alignment: .trailing)
                            }
                            .padding(.vertical, FileBrowserStyles.rowVerticalPadding)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowSeparatorTint(FileBrowserStyles.rowSeparatorTint)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteTrack(url, in: folderName) }
                            } label: {
                                Image(systemName: SystemImages.trash)
                            }
                            .tint(FileBrowserStyles.destructiveTint)
                            .accessibilityLabel(String(localized: .filebrowserDelete))
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.clear)
        .containerBackground(.clear, for: .navigation)
        .navigationTitle(folderName)
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
        .task {
            await viewModel.loadTracks(in: folderName)
        }
    }
}
