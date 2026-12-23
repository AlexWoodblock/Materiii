import Core
import SwiftUI
import UIKit

struct QueueView: View {
    @State private var viewModel: QueueViewModel
    @State private var activeIndicatorCycle = 0
    @State private var scrollRequest = 0

    let isPlaying: Bool
    let currentTitle: String?
    let currentAuthor: String?
    let onSelectTrack: (QueueTrack) -> Void
    let onDismiss: () -> Void

    init(
        viewModel: QueueViewModel,
        isPlaying: Bool,
        currentTitle: String?,
        currentAuthor: String?,
        onSelectTrack: @escaping (QueueTrack) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.isPlaying = isPlaying
        self.currentTitle = currentTitle
        self.currentAuthor = currentAuthor
        self.onSelectTrack = onSelectTrack
        self.onDismiss = onDismiss
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PlayerStyles.interSectionSpacing) {
            header
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)
                .background(glassPillBackground())
                .padding(.horizontal, PlayerStyles.pillEdgePadding)
                .padding(.vertical, PlayerStyles.pillVerticalPadding)

            queueList
        }
        .padding(.top, PlayerStyles.sheetTopPadding)
    }

    private func glassPillBackground() -> some View {
        RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
            .fill(PlayerStyles.glassMaterial)
            .shadow(
                color: .black.opacity(PlayerStyles.shadowOpacity),
                radius: PlayerStyles.sheetCornerRadius,
                x: 0,
                y: PlayerStyles.baseUnit / 2
            )
            .overlay(RoundedRectangle(cornerRadius: PlayerStyles.sheetCornerRadius)
                .stroke(
                    PlayerStyles.glassStrokeColor.opacity(PlayerStyles.strokeOpacity),
                    lineWidth: PlayerStyles.strokeLineWidth
                ))
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                Text(String(localized: .queueHeaderNowPlaying))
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
                Image(systemName: SystemImages.shuffle)
                    .font(.title3)
                    .foregroundStyle(viewModel.isShuffled ? Color.accentColor : .secondary)
            }
        }
    }

    private var queueList: some View {
        QueueTableView(
            tracks: viewModel.visibleTracks,
            totalRowCount: viewModel.displayItemCount,
            isPlaying: isPlaying,
            currentTrackID: viewModel.currentTrack?.id,
            activeIndicatorCycle: activeIndicatorCycle,
            scrollRequest: scrollRequest,
            scrollTargetRow: viewModel.currentTrackScrollIndex,
            onSelectTrack: { track, cycle in
                activeIndicatorCycle = cycle
                viewModel.currentTrack = track
                onSelectTrack(track)
            }
        )
        .onChange(of: viewModel.isShuffled) { _, _ in
            activeIndicatorCycle = 0
            scrollRequest += 1
        }
    }
}

private struct QueueTableView: UIViewRepresentable {
    let tracks: [QueueTrack]
    let totalRowCount: Int
    let isPlaying: Bool
    let currentTrackID: URL?
    let activeIndicatorCycle: Int
    let scrollRequest: Int
    let scrollTargetRow: Int?
    let onSelectTrack: (QueueTrack, Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UITableView {
        let tableView = UITableView(frame: .zero, style: .plain)
        tableView.dataSource = context.coordinator
        tableView.delegate = context.coordinator
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Coordinator.reuseIdentifier)
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = PlayerStyles.queueEstimatedRowHeight
        tableView.showsVerticalScrollIndicator = false
        tableView.allowsSelection = false
        tableView.delaysContentTouches = false
        context.coordinator.update(tableView)
        return tableView
    }

    func updateUIView(_ tableView: UITableView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.update(tableView)
    }

    final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        static let reuseIdentifier = "QueueRowCell"

        var parent: QueueTableView
        private var lastTracks: [QueueTrack] = []
        private var lastRowCount = -1
        private var lastScrollRequest = -1
        private var lastIsPlaying = false
        private var lastCurrentTrackID: URL?
        private var lastActiveIndicatorCycle = 0

        init(parent: QueueTableView) {
            self.parent = parent
        }

        func update(_ tableView: UITableView) {
            let tracksChanged = parent.tracks != lastTracks || parent.totalRowCount != lastRowCount
            let presentationChanged = parent.isPlaying != lastIsPlaying
                || parent.currentTrackID != lastCurrentTrackID
                || parent.activeIndicatorCycle != lastActiveIndicatorCycle
            let scrollRequested = parent.scrollRequest != lastScrollRequest

            lastTracks = parent.tracks
            lastRowCount = parent.totalRowCount
            lastIsPlaying = parent.isPlaying
            lastCurrentTrackID = parent.currentTrackID
            lastActiveIndicatorCycle = parent.activeIndicatorCycle

            if tracksChanged {
                tableView.reloadData()
            } else if presentationChanged {
                let indexPaths = tableView.indexPathsForVisibleRows ?? []
                for indexPath in indexPaths {
                    if let cell = tableView.cellForRow(at: indexPath) {
                        configure(cell, at: indexPath.row)
                    }
                }
            }

            if tracksChanged || scrollRequested {
                lastScrollRequest = parent.scrollRequest
                scrollToTarget(tableView)
            }
        }

        private func scrollToTarget(_ tableView: UITableView) {
            guard let row = parent.scrollTargetRow, row >= 0, row < parent.totalRowCount else { return }
            DispatchQueue.main.async { [weak tableView] in
                guard let tableView else { return }
                tableView.layoutIfNeeded()
                tableView.scrollToRow(at: IndexPath(row: row, section: 0), at: .top, animated: false)
            }
        }

        func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
            parent.totalRowCount
        }

        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(
                withIdentifier: Self.reuseIdentifier,
                for: indexPath
            )
            configure(cell, at: indexPath.row)
            return cell
        }

        private func configure(_ cell: UITableViewCell, at row: Int) {
            guard let item = QueueViewModel.displayItem(
                at: row,
                in: parent.tracks,
                totalRowCount: parent.totalRowCount
            ) else {
                return
            }

            switch item {
            case .separator:
                cell.contentConfiguration = UIHostingConfiguration {
                    QueueSeparatorRow()
                }
                cell.selectionStyle = .none
            case let .track(track, cycle, _):
                let showsIndicator = cycle == parent.activeIndicatorCycle
                    && track.id == parent.currentTrackID
                let isPlaying = parent.isPlaying
                cell.contentConfiguration = UIHostingConfiguration {
                    QueueTrackRow(
                        track: track,
                        showsIndicator: showsIndicator,
                        isPlaying: isPlaying,
                        onTap: { [weak self] in
                            self?.parent.onSelectTrack(track, cycle)
                        }
                    )
                }
                cell.selectionStyle = .none
            }
        }
    }
}

private struct QueueTrackRow: View {
    let track: QueueTrack
    let showsIndicator: Bool
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: PlayerStyles.innerSectionSpacing) {
                    Text(track.title)
                        .font(.body)
                    Text(track.author)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if showsIndicator {
                    AnimatedEqualizer(isPlaying: isPlaying)
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct QueueSeparatorRow: View {
    var body: some View {
        HStack {
            Spacer()
            Image(systemName: SystemImages.repeat)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.vertical, PlayerStyles.baseUnit)
    }
}
