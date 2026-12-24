import Core
import SwiftUI

struct FolderContentsView: View {
    let viewModel: FileBrowserViewModel
    let folderName: String
    let onDismiss: () -> Void

    @State private var searchText = ""

    @Environment(\.colorScheme)
    private var colorScheme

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
                            .foregroundStyle(FileBrowserStyles.actionColor(for: colorScheme))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await viewModel.shuffleAll(in: folderName)
                            onDismiss()
                        }
                    } label: {
                        Label(String(localized: .filebrowserShuffleAll), systemImage: SystemImages.shuffle)
                            .foregroundStyle(FileBrowserStyles.actionColor(for: colorScheme))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    ForEach(filteredTrackURLs, id: \.self) { url in
                        let meta = viewModel.metadata(for: folderName)[url]
                        let trackNumber = (trackURLs.firstIndex(of: url) ?? 0) + 1
                        Button {
                            Task { await viewModel.play(trackAt: url, in: folderName)
                                onDismiss()
                            }
                        } label: {
                            HStack {
                                Image(systemName: SystemImages.musicNote)
                                    .frame(width: FileBrowserStyles.fileIconSize)
                                    .foregroundStyle(Color.accentColor)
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
                            .padding(.horizontal, FileBrowserStyles.trackCellHorizontalPadding)
                            .padding(.vertical, FileBrowserStyles.trackCellVerticalPadding)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(trackCellBackground)
                            .contentShape(trackCellShape)
                        }
                        .buttonStyle(.plain)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(
                            top: FileBrowserStyles.trackCellVerticalInset,
                            leading: FileBrowserStyles.trackCellHorizontalInset,
                            bottom: FileBrowserStyles.trackCellVerticalInset,
                            trailing: FileBrowserStyles.trackCellHorizontalInset
                        ))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteTrack(url, in: folderName) }
                            } label: {
                                Image(systemName: SystemImages.trash)
                            }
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

    private var trackCellShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: FileBrowserStyles.trackCellCornerRadius,
            style: .continuous
        )
    }

    private var trackCellBackground: some View {
        trackCellShape
            .fill(FileBrowserStyles.trackCellFillColor
                .opacity(FileBrowserStyles.trackCellFillOpacity(for: colorScheme)))
    }
}
