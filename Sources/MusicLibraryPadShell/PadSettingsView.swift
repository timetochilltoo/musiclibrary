import MusicReadOnlyClient
import SwiftUI

struct PadSettingsView: View {
    struct Sharing {
        let status: String
        let revision: Int64?
        let verifiedAt: Date?
        let source: URL?
        let sourceUnavailable: Bool
        let checkingSource: Bool
        let controlsDisabled: Bool
        let progress: String?
        let updateAvailable: Bool
        let feedback: String?
        let retry: () -> Void
        let refresh: () -> Void
        let select: (Result<URL, Error>) -> Void
    }

    struct Folders {
        let roots: [ReadOnlyPlaybackRoot]?
        let mappings: [SMBRootMapping]
        let availability: [String: SMBRootAvailability]
        let checking: Bool
        let check: () -> Void
        let select: (Result<URL, Error>, String) -> Void
        let remove: (String) -> Void
    }

    struct Activity {
        let favourites: Int
        let recent: Int
        let playCounts: Int
        let resumePositions: Int
        let clearFavourites: () -> Void
        let clearRecent: () -> Void
        let clearPlayback: () -> Void
    }

    private enum FolderSelection {
        case sharing
        case playbackRoot(String)
    }

    private enum LocalReset {
        case favourites
        case playback

        var title: LocalizedStringKey {
            switch self {
            case .favourites: "Clear local favourites?"
            case .playback: "Clear local playback activity?"
            }
        }

        var actionTitle: LocalizedStringKey {
            switch self {
            case .favourites: "Clear Favourites"
            case .playback: "Clear Playback Activity"
            }
        }

        var detail: LocalizedStringKey {
            switch self {
            case .favourites: "Clears favourites saved on this device."
            case .playback: "Clears recently played albums, play counts, and saved track positions on this device."
            }
        }
    }

    @Environment(\.dismiss) private var dismiss
    @State private var choosingFolder = false
    @State private var folderSelection: FolderSelection?
    @State private var localReset: LocalReset?
    @Binding private var message: String?

    let sharing: Sharing
    let folders: Folders
    let activity: Activity

    init(sharing: Sharing, folders: Folders, activity: Activity, message: Binding<String?>) {
        self.sharing = sharing
        self.folders = folders
        self.activity = activity
        _message = message
    }

    var body: some View {
        NavigationStack {
            List {
                sharingSection
                playbackFolderSection
                activitySection
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
                let selection = folderSelection
                folderSelection = nil
                switch selection {
                case .sharing: sharing.select(result)
                case .playbackRoot(let id): folders.select(result, id)
                case nil: break
                }
            }
            .alert("Music Library", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .confirmationDialog(localReset?.title ?? "", isPresented: Binding(
                get: { localReset != nil },
                set: { if !$0 { localReset = nil } }
            ), presenting: localReset) { reset in
                Button(reset.actionTitle, role: .destructive) {
                    switch reset {
                    case .favourites: activity.clearFavourites()
                    case .playback: activity.clearPlayback()
                    }
                }
            } message: { reset in
                Text(reset.detail)
            }
        }
    }

    private var sharingSection: some View {
        Section("Shared Catalogue") {
            Text(sharing.status)
            if let source = sharing.source {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Sharing Folder")
                    Text(source.path).font(.caption).foregroundStyle(.secondary)
                }
            } else if sharing.sourceUnavailable {
                Text("The saved sharing folder is unavailable. Reconnect and retry, or choose the folder again.")
                    .font(.callout).foregroundStyle(.secondary)
                Button("Retry Sharing Folder", action: sharing.retry)
                    .disabled(sharing.controlsDisabled || sharing.checkingSource)
            }
            Button(sharing.source == nil ? "Choose Sharing Folder…" : "Change Sharing Folder…") {
                chooseFolder(for: .sharing)
            }
            .disabled(sharing.controlsDisabled)

            Button("Refresh Snapshot", action: sharing.refresh)
                .disabled(sharing.source == nil || sharing.controlsDisabled)

            if let progress = sharing.progress {
                ProgressView(progress)
            } else if sharing.updateAvailable {
                Label("Update available", systemImage: "arrow.down.circle")
                    .foregroundStyle(.secondary)
            } else if let feedback = sharing.feedback {
                Text(feedback).font(.callout).foregroundStyle(.secondary)
            }
            if let verifiedAt = sharing.verifiedAt {
                LabeledContent("Last Verified Refresh", value: verifiedAt.formatted(date: .abbreviated, time: .shortened))
            }
            if let revision = sharing.revision {
                LabeledContent("Catalogue Revision", value: String(revision))
            }
        }
    }

    private var playbackFolderSection: some View {
        let roots = folders.roots ?? []
        let rootIDs = Set(roots.map(\.id))
        let mappingsByID = Dictionary(folders.mappings.map { ($0.publishedRootID, $0) }, uniquingKeysWith: { first, _ in first })
        let names = Dictionary(grouping: roots.compactMap(\.displayName), by: { $0.lowercased() })

        return Section("Playback Folders") {
            if roots.isEmpty {
                Text(folders.roots == nil
                     ? "Refresh the shared catalogue to see its playback folders."
                     : "This snapshot has no playback folders.")
                    .foregroundStyle(.secondary)
            }
            ForEach(roots) { root in
                let duplicateName = (names[root.displayName?.lowercased() ?? ""]?.count ?? 0) > 1
                playbackFolderRow(root, mapping: mappingsByID[root.id], duplicateName: duplicateName)
            }
            ForEach(folders.mappings.filter { !rootIDs.contains($0.publishedRootID) }, id: \.publishedRootID) { mapping in
                VStack(alignment: .leading, spacing: 4) {
                    Text(mapping.localURL.lastPathComponent)
                    Text("Saved mapping outside this snapshot").font(.caption).foregroundStyle(.secondary)
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("Remove Mapping", role: .destructive) { folders.remove(mapping.publishedRootID) }
                }
            }
            if !folders.mappings.isEmpty {
                Button("Check Playback Folders", action: folders.check).disabled(folders.checking)
                if folders.checking { ProgressView("Checking playback folders…") }
            }
        }
    }

    private func playbackFolderRow(_ root: ReadOnlyPlaybackRoot, mapping: SMBRootMapping?, duplicateName: Bool) -> some View {
        let suffix = String(root.id.prefix(8))
        let title = root.displayName ?? "Playback Folder \(suffix)"
        let label = duplicateName ? "\(title) · \(suffix)" : title
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                if let mapping {
                    Text(mapping.localURL.path).font(.caption).foregroundStyle(.secondary)
                    Text(playbackRootStatus(root.id)).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(mapping == nil ? "Choose Folder…" : "Change Folder…") {
                chooseFolder(for: .playbackRoot(root.id))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(mapping == nil ? "Choose a folder for \(label)" : "Change the folder for \(label)")
        }
        .swipeActions(allowsFullSwipe: false) {
            if mapping != nil {
                Button("Remove Mapping", role: .destructive) { folders.remove(root.id) }
            }
        }
    }

    private var activitySection: some View {
        Section {
            LabeledContent("Favourites", value: String(activity.favourites))
            LabeledContent("Recently Played", value: String(activity.recent))
            LabeledContent("Albums With Play Counts", value: String(activity.playCounts))
            LabeledContent("Saved Track Positions", value: String(activity.resumePositions))
            Menu("Manage Local Data") {
                Button("Clear Recently Played", action: activity.clearRecent).disabled(activity.recent == 0)
                Button("Clear Playback Activity…", role: .destructive) { localReset = .playback }
                    .disabled(activity.recent == 0 && activity.playCounts == 0 && activity.resumePositions == 0)
                Button("Clear Favourites…", role: .destructive) { localReset = .favourites }
                    .disabled(activity.favourites == 0)
            }
        } header: {
            Text("On This Device")
        } footer: {
            Text("Listening activity and favourites are stored on this device.")
        }
    }

    private func chooseFolder(for selection: FolderSelection) {
        folderSelection = selection
        choosingFolder = true
    }

    private func playbackRootStatus(_ id: String) -> String {
        switch folders.availability[id] {
        case .available: "Available"
        case .offline: "Offline · Reconnect or choose the folder again"
        case .checking, nil: "Checking…"
        }
    }
}
