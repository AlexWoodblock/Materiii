import Core
import SwiftUI

// TODOWDB: remove dumbass one-liners
struct FolderContentsView: View {
    let viewModel: FileBrowserViewModel
    let folderName: String
    let onDismiss: () -> Void

    var body: some View {
        let trackURLs = viewModel.tracks(for: folderName)

        return VStack {
            if trackURLs.isEmpty {
                ContentUnavailableView(
                    String(localized: "filebrowser.emptyFolder"),
                    systemImage: SystemImages.musicNote,
                    description: Text(String(localized: "filebrowser.emptyFolderDescription"))
                )
            } else {
                List {
                    Button {
                        Task { await viewModel.playAll(in: folderName)
                            onDismiss()
                        }
                    } label: {
                        Label(String(localized: "filebrowser.playAll"), systemImage: SystemImages.playCircle)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await viewModel.shuffleAll(in: folderName)
                            onDismiss()
                        }
                    } label: {
                        Label(String(localized: "filebrowser.shuffleAll"), systemImage: SystemImages.shuffle)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)

                    ForEach(trackURLs, id: \.self) { url in
                        let meta = viewModel.metadata(for: folderName)[url]
                        Button {
                            Task { await viewModel.play(trackAt: url)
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
                            }
                            .padding(.vertical, FileBrowserStyles.rowVerticalPadding)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle(folderName)
        .task {
            await viewModel.loadTracks(in: folderName)
        }
    }
}
