import Core
import SwiftUI
import UniformTypeIdentifiers

// TODOWDB: fix the mess here
struct PlayerView: View {
    let viewModel: PlayerViewModel
    let importViewModel: ImportViewModel

    @State private var showingQueue = false
    @State private var showingImportChoice = false
    @State private var showingFolderPicker = false
    @State private var showingFilePicker = false
    @State private var showingFolderNameAlert = false
    @State private var showingDestinationSheet = false
    @State private var folderName = ""

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: PlayerStyles.interSectionSpacing) {
                    Spacer()

                    ZStack {
                        TimelineView(.animation(minimumInterval: 1 / 60)) { _ in
                            EqualizerView(
                                buckets: viewModel.frequencyBuckets,
                                isPlaying: viewModel.playbackState == .playing
                            )
                        }

                        Color.clear
                            .contentShape(Rectangle())
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .gesture(DragGesture(minimumDistance: PlayerStyles.swipeTranslationThreshold)
                                .onEnded { value in
                                    let velocity = abs(value.velocity.width)
                                    let translation = value.translation.width
                                    guard velocity >= PlayerStyles.swipeVelocityThreshold else { return }
                                    if translation < 0 {
                                        Task { await viewModel.next() }
                                    } else {
                                        Task { await viewModel.previous() }
                                    }
                                })
                    }
                    .frame(maxWidth: .infinity)

                    PlayerControls(
                        trackName: viewModel.trackName,
                        title: viewModel.metadata?.title,
                        author: viewModel.metadata?.author,
                        game: viewModel.metadata?.game,
                        hasLoadError: viewModel.hasLoadError,
                        isPlaying: viewModel.playbackState == .playing,
                        isLooping: viewModel.isLooping,
                        elapsedSeconds: viewModel.elapsedSeconds,
                        totalSeconds: viewModel.totalSeconds,
                        onPrevious: { await viewModel.previous() },
                        onTogglePlayPause: { await viewModel.togglePlayPause() },
                        onNext: { await viewModel.next() },
                        onToggleLooping: { await viewModel.toggleLooping() },
                        onShowQueue: { showingQueue = true }
                    )
                }

                if case let .importing(progress, _) = importViewModel.state {
                    importingOverlay(progress: progress)
                }
            }
            .task {
                await viewModel.loadInitial()
            }
            .alert(
                String(localized: "alert.title.error"),
                isPresented: Binding(
                    get: { viewModel.error != nil },
                    set: {
                        if !$0 {
                            viewModel.dismissError()
                        }
                    }
                )
            ) {
                Button(String(localized: "alert.button.ok")) { viewModel.dismissError() }
            } message: {
                Text(viewModel.error ?? "")
            }
            .alert(
                String(localized: "import.title"),
                isPresented: Binding(
                    get: {
                        if case .completed = importViewModel.state {
                            return true
                        }
                        if case .failed = importViewModel.state {
                            return true
                        }
                        return false
                    },
                    set: {
                        if !$0 {
                            importViewModel.hide()
                        }
                    }
                )
            ) {
                Button(String(localized: "alert.button.ok")) { importViewModel.hide() }
            } message: {
                switch importViewModel.state {
                case let .completed(result):
                    if result.skippedCount > 0 {
                        Text(String(
                            format: String(localized: "import.completedWithSkipped"),
                            result.importedCount,
                            result.skippedCount
                        ))
                    } else {
                        Text(String(format: String(localized: "import.completed"), result.importedCount))
                    }
                case let .failed(error):
                    Text(String(format: String(localized: "import.failed"), error.localizedDescription))
                default:
                    Text("")
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        switch importViewModel.state {
                        case .importing:
                            break
                        default:
                            showingImportChoice = true
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .confirmationDialog(String(localized: "import.title"), isPresented: $showingImportChoice) {
                        Button(String(localized: "import.pickFolder")) {
                            showingFolderPicker = true
                        }
                        Button(String(localized: "import.pickFiles")) {
                            showingFilePicker = true
                        }
                        Button(String(localized: "alert.button.ok"), role: .cancel) {}
                    }

                    // TODOWDB: remove test import
                    Button {
                        importViewModel.startTestImport()
                    } label: {
                        Image(systemName: "flask")
                    }
                }
            }
        }
        .sheet(isPresented: $showingQueue) {
            QueueView(
                viewModel: viewModel.queueViewModel,
                isPlaying: viewModel.playbackState == .playing,
                currentTitle: viewModel.metadata?.title,
                currentAuthor: viewModel.metadata?.author,
                onSelectTrack: { track in
                    Task { await viewModel.selectTrack(track) }
                },
                onDismiss: { showingQueue = false }
            )
            .padding(.top, PlayerStyles.sheetTopPadding)
            .presentationDetents([.fraction(PlayerStyles.sheetDetentFraction)])
            .presentationCornerRadius(PlayerStyles.sheetCornerRadius)
        }
        .sheet(isPresented: $showingDestinationSheet) {
            destinationPicker
                .onAppear { importViewModel.loadExistingFolders() }
        }
        .alert(String(localized: "import.folderNamePrompt"), isPresented: $showingFolderNameAlert) {
            TextField(String(localized: "import.folderNamePrompt"), text: $folderName)
            Button(String(localized: "alert.button.ok")) {
                if case let .pickingFolderName(_, folderURL) = importViewModel.state {
                    importViewModel.confirmFolderImport(name: folderName, folderURL: folderURL)
                }
            }
            Button(String(localized: "alert.button.ok"), role: .cancel) {
                importViewModel.hide()
            }
        } message: {
            Text(String(localized: "import.folderNamePrompt"))
        }
        .fileImporter(
            isPresented: $showingFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case let .success(urls):
                guard let url = urls.first else { return }
                importViewModel.startFolderImport(folderURL: url)
                if case let .pickingFolderName(name, _) = importViewModel.state {
                    folderName = name
                    showingFolderNameAlert = true
                }
            case .failure:
                break
            }
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: utTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case let .success(urls):
                guard !urls.isEmpty else { return }
                importViewModel.startFileImport(fileURLs: urls)
                switch importViewModel.state {
                case let .pickingFolderName(name, _):
                    folderName = name
                    showingFolderNameAlert = true
                case .pickingDestination:
                    showingDestinationSheet = true
                default:
                    break
                }
            case .failure:
                break
            }
        }
    }

    // MARK: - Importing Overlay

    private func importingOverlay(progress: Double) -> some View {
        PlayerStyles.overlayColor.opacity(ImportStyles.overlayOpacity)
            .ignoresSafeArea()
            .overlay(
                VStack(spacing: ImportStyles.interSectionSpacing) {
                    ProgressView(value: progress, total: 1.0)
                        .progressViewStyle(.linear)
                        .frame(width: ImportStyles.progressViewWidth)
                        .tint(PlayerStyles.overlayContentColor)
                    Text(String(localized: "import.title"))
                        .font(.caption)
                        .foregroundColor(PlayerStyles.overlayContentColor)
                }
                .padding()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: ImportStyles.sheetCornerRadius))
            )
    }

    // MARK: - Destination Picker Sheet

    private var destinationPicker: some View {
        NavigationStack {
            List {
                Button(String(localized: "import.newFolder")) {
                    folderName = ""
                    showingFolderNameAlert = true
                    showingDestinationSheet = false
                }
                .font(.body)

                ForEach(importViewModel.existingFolderNames, id: \.self) { folderName in
                    Button(folderName) {
                        if case let .pickingDestination(fileURL) = importViewModel.state {
                            importViewModel.confirmFileImport(urls: [fileURL], to: folderName)
                            showingDestinationSheet = false
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle(String(localized: "import.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "alert.button.ok")) {
                        importViewModel.hide()
                        showingDestinationSheet = false
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private var utTypes: [UTType] {
        SystemTypeResolver.supportedExtensions.compactMap { UTType(filenameExtension: $0) }
    }
}
