// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct DiagnosticsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.appTheme) private var theme
    @State private var exporting = false
    @State private var bundle: DiagnosticZip?
    @State private var exportTask: Task<Void, Never>?
    @State private var level = LevelFilter.all
    @State private var search = ""
    @State private var sessionLogs: [URL] = []

    /// The newest "Game crashed" event (module names only), written when a session ends.
    static func latestCrash(in lines: [String]) -> (game: String, category: String, module: String)? {
        for line in lines.reversed() where line.contains("Game crashed") {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let metadata = object["metadata"] as? [String: String] else { continue }
            return (metadata["game"] ?? "?", metadata["category"] ?? "unknown", metadata["module"] ?? "unknown")
        }
        return nil
    }

    enum LevelFilter: Hashable { case all, warnings, errors }

    private var entries: [LogEntry] { model.logLines.map(LogEntry.init(line:)) }

    private var filtered: [LogEntry] {
        entries.filter { entry in
            let levelMatches = switch level {
            case .all: true
            case .warnings: ["warning", "error", "fault"].contains(entry.level)
            case .errors: ["error", "fault"].contains(entry.level)
            }
            return levelMatches && (search.isEmpty || entry.message.localizedCaseInsensitiveContains(search)
                || entry.category.localizedCaseInsensitiveContains(search) || entry.details.localizedCaseInsensitiveContains(search))
        }
    }

    /// Events in a row with the same message, folded into one: a refresh logs dozens of responses.
    static func folded(_ entries: [LogEntry]) -> [(entry: LogEntry, count: Int)] {
        entries.reduce(into: []) { result, entry in
            if let last = result.last, last.entry.message == entry.message, last.entry.category == entry.category, last.entry.level == entry.level {
                result[result.count - 1] = (entry, last.count + 1)
            } else { result.append((entry, 1)) }
        }
    }

    var body: some View {
        // A summary panel beside the event list, both glass, filling the page.
        HStack(alignment: .top, spacing: 16) {
            summary
                .frame(width: 280)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(18)
                .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
            events
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .pageBackground()
        .navigationTitle("Diagnostics")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .toolbar {
            if model.isExporting {
                ToolbarItem { ProgressView().controlSize(.small) }
            }
        }
        .fileExporter(
            isPresented: $exporting,
            document: bundle,
            contentType: .zip,
            defaultFilename: Self.defaultFilename()
        ) { _ in
            // Saved or cancelled, the temporary copy is no longer needed.
            if let file = bundle?.url {
                Task { await TemporaryDiagnosticBundle.discard(file) }
            }
            bundle = nil
        }
        .task {
            await model.refreshLogs()
            let folder = model.paths.logs
            sessionLogs = await Task.detached { Self.sessionLogs(in: folder) }.value
        }
        .onDisappear {
            exportTask?.cancel()
            exportTask = nil
            if let file = bundle?.url, !exporting {
                Task { await TemporaryDiagnosticBundle.discard(file) }
                bundle = nil
            }
        }
    }

    private var summary: some View {
        let all = entries
        let errors = all.filter { ["error", "fault"].contains($0.level) }.count
        let warnings = all.filter { $0.level == "warning" }.count
        return VStack(alignment: .leading, spacing: 14) {
            Label("Last Crash", systemImage: "exclamationmark.triangle").font(.headline)
            if let crash = Self.latestCrash(in: model.logLines) {
                HStack(spacing: 12) {
                    if let game = model.visibleGames.first(where: { $0.id == crash.game }) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 44)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.visibleGames.first { $0.id == crash.game }?.name ?? crash.game).font(.callout.weight(.semibold))
                        Text(verbatim: crash.module).font(.caption.monospaced()).foregroundStyle(.orange)
                        Text(verbatim: crash.category).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                Label("No crash in recent events", systemImage: "checkmark.circle.fill")
                    .labelStyle(TintedIconLabelStyle(tint: .green))
                    .font(.callout)
            }
            Divider()
            Label("Recent Events", systemImage: "list.bullet.rectangle").font(.headline)
            HStack(spacing: 10) {
                count(all.count, "Events", tint: .secondary)
                count(warnings, "Warnings", tint: .orange)
                count(errors, "Errors", tint: .red)
            }
            Divider()
            Label("Game Sessions", systemImage: "gamecontroller").font(.headline)
            ForEach(sessionLogs.prefix(5), id: \.self) { url in
                Button { NSWorkspace.shared.open(url) } label: { sessionRow(url) }
                    .buttonStyle(.mgPlain)
                    .help("Open")
            }
            if sessionLogs.isEmpty {
                Text("No session logs yet").font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                Button { NSWorkspace.shared.open(model.paths.logs) } label: {
                    Label("Open Logs Folder", systemImage: "folder").frame(maxWidth: .infinity)
                }
                Button { export() } label: {
                    Label("Export Diagnostic Bundle…", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                    .disabled(model.isExporting)
                    .help("Save a zip with system details and redacted logs to share in a bug report")
            }
            .buttonStyle(.mgSecondary)
            .controlSize(.large)
        }
    }

    /// Per-session game logs (`<game>-<date>-<time>.log`), newest first.
    nonisolated private static func modified(_ url: URL) -> Date {
        ((try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate) ?? .distantPast
    }

    nonisolated private static func sessionLogs(in folder: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { $0.pathExtension == "log" && $0.lastPathComponent.contains("-") }
            .sorted { modified($0) > modified($1) }
    }

    private func sessionRow(_ url: URL) -> some View {
        let gameID = String(url.lastPathComponent.split(separator: "-").dropLast(2).joined(separator: "-"))
        let game = model.visibleGames.first { $0.id == gameID } ?? LauncherGame.all.first { $0.id == gameID }
        let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? nil
        return HStack(spacing: 10) {
            if let game { GameAvatar(game: game, art: model.gameArt[game.id], size: 26) }
            Text(game?.name ?? gameID).font(.callout).lineLimit(1)
            Spacer(minLength: 4)
            if let date { Text(date, format: .dateTime.day().month(.abbreviated).hour().minute()).font(.caption).foregroundStyle(.secondary) }
        }
        .contentShape(.rect)
    }

    private func count(_ value: Int, _ title: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number).font(.title2.weight(.semibold)).monospacedDigit().foregroundStyle(tint == .secondary ? .primary : tint)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder private var events: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                GlassPicker("Level", selection: $level, style: .segmented,
                    options: [(.all, String(localized: "All")), (.warnings, String(localized: "Warnings")), (.errors, String(localized: "Errors"))])
                .labelsHidden()
                .fixedSize()
                TextField("Search", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Search")
                    .frame(maxWidth: 260)
                Spacer()
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refreshLogs() } }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.mgSecondary)
                    .uiSound(.refresh)
                    .help("Reload recent events")
            }
            .padding(14)
            Divider()
            let rows = Array(Self.folded(filtered).reversed())
            if rows.isEmpty {
                ContentUnavailableView(
                    model.logLines.isEmpty ? "No events yet" : "No matching events",
                    systemImage: "text.alignleft",
                    description: Text("Installs, updates and errors are recorded here.")
                )
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                            LogRow(entry: row.entry, count: row.count)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 5)
                                .background(index.isMultiple(of: 2) ? Color.clear : Color.primary.opacity(0.04))
                        }
                    }
                    .textSelection(.enabled)
                    .padding(.vertical, 8)
                }
            }
        }
        .clipShape(.rect(cornerRadius: 24, style: .continuous))
    }

    private func export() {
        // Build the complete bundle first; the save panel only ever gets a finished file.
        exportTask = Task {
            guard let file = try? await model.makeDiagnosticBundle() else { return }
            // Closed while the bundle was being built: nobody will save it.
            guard !Task.isCancelled else {
                await TemporaryDiagnosticBundle.discard(file)
                return
            }
            bundle = DiagnosticZip(url: file)
            exporting = true
        }
    }

    static func defaultFilename(now: Date = .now) -> String {
        // The user's local date, not UTC, so a late-evening export isn't named for tomorrow or yesterday.
        "Gachapon-Diagnostics-\(now.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()))"
    }
}

/// One Gachapon JSONL event, formatted for reading. Lines that aren't valid JSON are
/// shown as they are, so nothing is hidden from the user.
struct LogEntry {
    var time = ""
    var level = "info"
    var category = ""
    var message: String
    var details = ""

    init(line: String) {
        guard let data = line.data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let message = object["message"] as? String else {
            self.message = line
            return
        }
        self.message = message
        level = object["level"] as? String ?? "info"
        category = object["category"] as? String ?? ""
        if let ts = object["ts"] as? String, let date = try? Date(ts, strategy: .iso8601) {
            time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).second(.twoDigits))
        }
        if let metadata = object["metadata"] as? [String: Any], !metadata.isEmpty {
            details = metadata.keys.sorted().map { "\($0)=\(metadata[$0].map { "\($0)" } ?? "")" }.joined(separator: "  ")
        }
    }
}

private struct LogRow: View {
    let entry: LogEntry
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(entry.time)
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .leading)
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 14)
                .accessibilityLabel(levelName)
            Text(entry.category)
                .foregroundStyle(.secondary)
                .frame(width: 84, alignment: .leading)
                .lineLimit(1)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(entry.message)
                    if count > 1 {
                        Text(count, format: .number).fontWeight(.semibold).foregroundStyle(.secondary)
                            .padding(.horizontal, 6).background(.primary.opacity(0.1), in: .capsule)
                    }
                }
                if !entry.details.isEmpty {
                    Text(entry.details).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(.caption, design: .monospaced))
    }

    private var symbol: String {
        switch entry.level {
        case "error", "fault": "xmark.octagon.fill"
        case "warning": "exclamationmark.triangle.fill"
        default: "circle.fill"
        }
    }

    /// The level stays English in the log itself; only its spoken name is localized.
    private var levelName: Text {
        switch entry.level {
        case "error", "fault": Text("Error", comment: "Diagnostics event level")
        case "warning": Text("Warning", comment: "Diagnostics event level")
        default: Text("Info", comment: "Diagnostics event level")
        }
    }

    private var tint: Color {
        switch entry.level {
        case "error", "fault": .red
        case "warning": .orange
        default: .secondary.opacity(0.5)
        }
    }
}

/// A finished diagnostic zip on disk, handed to the save panel as-is.
struct DiagnosticZip: FileDocument {
    static let readableContentTypes: [UTType] = [.zip]
    let url: URL

    init(url: URL) { self.url = url }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        try FileWrapper(url: url, options: .immediate)
    }
}
