import Core
import SwiftUI

struct FolderContentsView: View {
    let viewModel: FileBrowserViewModel
    let folderName: String

    var body: some View {
        let trackURLs = viewModel.tracks(for: folderName)
        let subfolderNames = viewModel.subfolders(for: folderName)

        return VStack {
            if trackURLs.isEmpty, subfolderNames.isEmpty {
                ContentUnavailableView(
                    String(localized: "filebrowser.emptyFolder"),
                    systemImage: SystemImages.musicNote,
                    description: Text(String(localized: "filebrowser.emptyFolderDescription"))
                )
            } else {
                List {
                    Section {
                        ForEach(subfolderNames, id: \.self) { subfolder in
                            NavigationLink(value: "\(folderName)/\(subfolder)") {
                                HStack {
                                    Image(systemName: SystemImages.musicNoteList)
                                        .frame(width: FileBrowserStyles.folderIconSize)
                                        .foregroundStyle(Color.accentColor)
                                    Text(subfolder)
                                        .padding(.vertical, FileBrowserStyles.rowVerticalPadding)
                                }
                            }
                        }
                    }

                    Button {
                        // TODOWDB: GENERATED: playAll
                    } label: {
                        Label(String(localized: "filebrowser.playAll"), systemImage: SystemImages.playCircle)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)

                    Button {
                        // TODOWDB: GENERATED: shuffleAll
                    } label: {
                        Label(String(localized: "filebrowser.shuffleAll"), systemImage: SystemImages.shuffle)
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)

                    ForEach(trackURLs, id: \.self) { url in
                        let meta = viewModel.metadata(for: folderName)[url]
                        Button {
                            // TODOWDB: GENERATED: play single track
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
            await viewModel.loadSubfolders(in: folderName)
        }
    }
}
