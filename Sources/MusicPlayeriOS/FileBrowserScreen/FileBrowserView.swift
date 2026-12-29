import Core
import MetadataDB
import SwiftUI

// TODODWB: fix it hanging first time after launch
struct FileBrowserView: View {
    @Environment(\.playerAccentColor)
    private var accentColor

    @State private var viewModel: FileBrowserViewModel
    @State private var searchText = ""
    @State private var folderToRename: String?
    @State private var renameText = ""
    @State private var showingRenameAlert = false
    @State private var showingDisclaimer = false
    let onDismiss: () -> Void

    init(
        trackFactory: QueueTrackFactory,
        metadataCache: MetadataCache,
        onDismiss: @escaping () -> Void,
        onStartPlayback: @escaping ([QueueTrack], Bool, Int, String) async -> Void,
        onTracksDeleted: @escaping ([URL]) async -> Void,
        onFolderRenamed: @escaping (String, String, [URL: URL]) async -> Void
    ) {
        let vm = FileBrowserViewModel(metadataCache: metadataCache, trackFactory: trackFactory)
        vm.onStartPlayback = onStartPlayback
        vm.onTracksDeleted = onTracksDeleted
        vm.onFolderRenamed = onFolderRenamed
        _viewModel = State(initialValue: vm)
        self.onDismiss = onDismiss
    }

    private var filteredFolders: [String] {
        let folders = viewModel.folders
        guard !searchText.isEmpty else { return folders }
        return folders.filter { $0.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    ProgressView()
                } else if let error = viewModel.errorMessage {
                    ContentUnavailableView(
                        String(localized: .filebrowserError),
                        systemImage: SystemImages.exclamationmarkCircle,
                        description: Text(error)
                    )
                } else if viewModel.folders.isEmpty {
                    ContentUnavailableView(
                        String(localized: .filebrowserEmpty),
                        systemImage: SystemImages.musicNoteList,
                        description: Text(String(localized: .filebrowserEmptyDescription))
                    )
                } else if filteredFolders.isEmpty {
                    ContentUnavailableView(
                        String(localized: .filebrowserSearchNoResults),
                        systemImage: SystemImages.magnifyingglass,
                        description: Text(String(localized: .filebrowserSearchNoResultsDescription))
                    )
                } else {
                    List(filteredFolders, id: \.self) { folder in
                        NavigationLink(value: folder) {
                            HStack {
                                Image(systemName: SystemImages.musicNoteList)
                                    .frame(width: FileBrowserStyles.folderIconSize)
                                    .foregroundStyle(accentColor)
                                Text(folder)
                                    .padding(.vertical, FileBrowserStyles.rowVerticalPadding)
                            }
                        }
                        .listRowSeparatorTint(FileBrowserStyles.rowSeparatorTint)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteFolder(folder) }
                            } label: {
                                Image(systemName: SystemImages.trash)
                            }
                            .tint(FileBrowserStyles.destructiveTint)
                            .accessibilityLabel(String(localized: .filebrowserDelete))

                            Button {
                                folderToRename = folder
                                renameText = folder
                                showingRenameAlert = true
                            } label: {
                                Image(systemName: SystemImages.pencil)
                            }
                            .tint(accentColor)
                            .accessibilityLabel(String(localized: .filebrowserRename))
                        }
                    }
                    .alert(String(localized: .filebrowserRenameTitle), isPresented: $showingRenameAlert) {
                        TextField(String(localized: .filebrowserRenamePlaceholder), text: $renameText)
                        Button(String(localized: .importSave)) {
                            guard let folder = folderToRename else { return }
                            let newName = renameText
                            folderToRename = nil
                            Task { await viewModel.renameFolder(folder, to: newName) }
                        }
                        Button(String(localized: .alertButtonCancel), role: .cancel) {
                            folderToRename = nil
                        }
                    }
                    .navigationDestination(for: String.self) { folder in
                        FolderContentsView(
                            viewModel: viewModel,
                            folderName: folder,
                            onDismiss: onDismiss
                        )
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .containerBackground(.clear, for: .navigation)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: FileBrowserStyles.switcherSpacing) {
                    ThemeSwitcherPill()
                    VisualizationStyleSwitcherPill()
                }
                .padding(.bottom, FileBrowserStyles.themeSwitcherBottomPadding)
            }
            .navigationTitle(String(localized: .filebrowserTitle))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingDisclaimer = true
                    } label: {
                        Image(systemName: SystemImages.infoCircle)
                            .foregroundStyle(accentColor)
                    }
                    .accessibilityLabel(String(localized: .disclaimerButtonInfo))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        onDismiss()
                    } label: {
                        Image(systemName: SystemImages.xmark)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(accentColor)
                    }
                }
            }
            .alert(
                String(localized: .alertTitleError),
                isPresented: Binding(
                    get: { viewModel.operationErrorMessage != nil },
                    set: {
                        if !$0 {
                            viewModel.dismissOperationError()
                        }
                    }
                )
            ) {
                Button(String(localized: .alertButtonOk)) { viewModel.dismissOperationError() }
            } message: {
                Text(viewModel.operationErrorMessage ?? "")
            }
            .task {
                await viewModel.loadFolders()
            }
        }
        .background(Color.clear)
        .containerBackground(.clear, for: .navigation)
        .sheet(isPresented: $showingDisclaimer) {
            DisclaimerView()
                .presentationDetents([.fraction(DisclaimerStyles.sheetDetentFraction)])
                .presentationCornerRadius(DisclaimerStyles.sheetCornerRadius)
        }
    }
}
