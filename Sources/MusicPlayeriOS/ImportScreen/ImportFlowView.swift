import Core
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Main View

struct ImportFlowView: View {
    @Environment(ImportViewModel.self)
    private var viewModel

    @State private var showingImportChoice = false
    @State private var showingFolderPicker = false
    @State private var showingFilePicker = false
    @State private var showingFolderNameAlert = false
    @State private var showingDestinationSheet = false
    @State private var folderName = ""

    private static let utTypes: [UTType] = SystemTypeResolver.supportedExtensions.compactMap {
        UTType(filenameExtension: $0)
    }

    private var resultAlertBinding: Binding<Bool> {
        Binding(
            get: {
                if case .completed = viewModel.state {
                    return true
                }
                if case .failed = viewModel.state {
                    return true
                }
                return false
            },
            set: {
                if !$0 {
                    viewModel.hide()
                }
            }
        )
    }

    var body: some View {
        ZStack {
            if case let .importing(progress, _) = viewModel.state {
                ImportingOverlay(progress: progress)
            }
        }
        .toolbar {
            ImportToolbarButtons(
                viewModel: viewModel,
                showingImportChoice: $showingImportChoice,
                onPickFolder: { showingFolderPicker = true },
                onPickFiles: { showingFilePicker = true }
            )
        }
        .alert(
            viewModel.state.isCompleted
                ? String(localized: "alert.title.success")
                : String(localized: "alert.title.error"),
            isPresented: resultAlertBinding
        ) {
            Button(String(localized: "alert.button.ok")) { viewModel.hide() }
        } message: {
            switch viewModel.state {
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
        .alert(String(localized: "import.folderNamePrompt"), isPresented: $showingFolderNameAlert) {
            TextField(String(localized: "import.folderNamePrompt"), text: $folderName)
            Button(String(localized: "alert.button.ok")) {
                if case let .pickingFolderName(_, folderURL) = viewModel.state {
                    viewModel.confirmFolderImport(name: folderName, folderURL: folderURL)
                }
            }
            Button(String(localized: "alert.button.ok"), role: .cancel) { viewModel.hide() }
        } message: {
            Text(String(localized: "import.folderNamePrompt"))
        }
        .fileImporter(
            isPresented: $showingFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) {
            handleFolderPicked($0)
        }
        .fileImporter(
            isPresented: $showingFilePicker,
            allowedContentTypes: Self.utTypes,
            allowsMultipleSelection: true
        ) {
            handleFilesPicked($0)
        }
        .sheet(isPresented: $showingDestinationSheet) {
            DestinationPickerView(
                viewModel: viewModel,
                folderName: $folderName,
                showingFolderNameAlert: $showingFolderNameAlert,
                showingDestinationSheet: $showingDestinationSheet
            )
            .onAppear { viewModel.loadExistingFolders() }
        }
    }

    private func handleFolderPicked(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first else { return }
            viewModel.startFolderImport(folderURL: url)
            if case let .pickingFolderName(name, _) = viewModel.state {
                folderName = name
                showingFolderNameAlert = true
            }
        case .failure:
            break
        }
    }

    private func handleFilesPicked(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard !urls.isEmpty else { return }
            viewModel.startFileImport(fileURLs: urls)
            switch viewModel.state {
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

// MARK: - Toolbar Buttons

private struct ImportToolbarButtons: ToolbarContent {
    let viewModel: ImportViewModel
    @Binding var showingImportChoice: Bool
    let onPickFolder: () -> Void
    let onPickFiles: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button {
                switch viewModel.state {
                case .importing:
                    break
                default:
                    showingImportChoice = true
                }
            } label: {
                Image(systemName: SystemImages.plus)
            }
            .confirmationDialog(String(localized: "import.title"), isPresented: $showingImportChoice) {
                Button(String(localized: "import.pickFolder")) { onPickFolder() }
                Button(String(localized: "import.pickFiles")) { onPickFiles() }
                Button(String(localized: "alert.button.ok"), role: .cancel) {}
            }

            // TODOWDB: remove!
            Button { viewModel.startTestImport() } label: {
                Image(systemName: SystemImages.flask)
            }
        }
    }
}

// MARK: - Importing Overlay

private struct ImportingOverlay: View {
    let progress: Double

    var body: some View {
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
}

// MARK: - Destination Picker

private struct DestinationPickerView: View {
    let viewModel: ImportViewModel
    @Binding var folderName: String
    @Binding var showingFolderNameAlert: Bool
    @Binding var showingDestinationSheet: Bool

    var body: some View {
        NavigationStack {
            List {
                Button(String(localized: "import.newFolder")) {
                    folderName = ""
                    showingFolderNameAlert = true
                    showingDestinationSheet = false
                }
                .font(.body)

                ForEach(viewModel.existingFolderNames, id: \.self) { name in
                    Button(name) {
                        if case let .pickingDestination(fileURL) = viewModel.state {
                            viewModel.confirmFileImport(urls: [fileURL], to: name)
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
                        viewModel.hide()
                        showingDestinationSheet = false
                    }
                }
            }
        }
    }
}
