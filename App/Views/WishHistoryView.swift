// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import LauncherCore
import SwiftUI
import WebKit

/// Wish / Warp / Signal history for one game: pity, 5-stars and recent pulls per banner.
struct WishHistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let game: LauncherGame
    @State private var pulls: [WishHistory.Pull] = []
    @State private var banner = ""
    @State private var loading = false
    @State private var failure: WishHistory.Failure?
    @State private var showsHoYoLAB = false

    /// HoYoLAB's own Signal Search record page (ZZZ Global). It uses the HoYoLAB sign-in that
    /// WebKit keeps in its default store; Gachapon never reads those cookies.
    static func hoyolabRecordURL(_ definition: GameDefinition?) -> URL? {
        guard let definition, definition.family == .zzz, definition.region == .global else { return nil }
        return URL(string: "https://act.hoyolab.com/zzz/event/gacha-record/index.html")
    }

    private var definition: GameDefinition? { GameDefinition.find(game.id) }
    private var banners: [WishHistory.Banner] { definition.map { WishHistory.banners($0.family) } ?? [] }
    private var store: WishHistoryStore { WishHistoryStore(folder: model.paths.root.appendingPathComponent("WishHistory", isDirectory: true)) }

    static func title(_ family: GameFamily?) -> String {
        switch family {
        case .starrail: String(localized: "Warp History")
        case .zzz: String(localized: "Signal History")
        default: String(localized: "Wish History")
        }
    }

    var body: some View {
        if showsHoYoLAB, let url = Self.hoyolabRecordURL(definition) {
            VStack(spacing: 12) {
                HStack {
                    Button("Back", systemImage: "chevron.left") { showsHoYoLAB = false }.buttonStyle(.glass)
                    Spacer()
                    Text("HoYoLAB").font(.headline)
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                }
                WebView(url: url).clipShape(.rect(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
            .frame(width: 900, height: 680)
        } else {
            history
        }
    }

    private var history: some View {
        let selected = pulls.filter { $0.banner == banner }
        let pity = WishHistory.pity(selected)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 40)
                Text(Self.title(definition?.family)).font(.title2.weight(.semibold))
                Spacer()
                if loading { ProgressView().controlSize(.small) }
                if Self.hoyolabRecordURL(definition) != nil {
                    Button("HoYoLAB", systemImage: "globe") { showsHoYoLAB = true }
                        .buttonStyle(.glass)
                        .help("Open HoYoLAB's Signal Search records and sign in once")
                }
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await refresh() } }
                    .buttonStyle(.glass)
                    .disabled(loading)
                    .help("Reads the history link the game saved after you opened its history screen")
            }
            Picker("Banner", selection: $banner) {
                ForEach(banners) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if let failure { notice(failure) } else if pulls.isEmpty && !loading { notice(.noLink) }
            HStack(spacing: 12) {
                stat(Text(selected.count, format: .number), "Pulls")
                stat(Text(pity.fiveStars.count, format: .number), "5-Stars")
                stat(Text(pity.current, format: .number), "Current Pity")
                stat(pity.fiveStars.isEmpty ? Text(verbatim: "–")
                    : Text(Double(pity.fiveStars.map(\.pity).reduce(0, +)) / Double(pity.fiveStars.count), format: .number.precision(.fractionLength(1))),
                    "Average Pity")
            }
            HStack(alignment: .top, spacing: 16) {
                panel("5-Stars") {
                    ForEach(pity.fiveStars, id: \.pull.id) { item in
                        HStack {
                            Text(item.pull.name).font(.callout.weight(.semibold)).foregroundStyle(.orange)
                            Spacer()
                            Text(item.pity, format: .number).font(.callout.monospacedDigit())
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(item.pity >= 75 ? Color.red.opacity(0.25) : Color.green.opacity(0.25), in: .capsule)
                        }
                    }
                }
                panel("Recent Pulls") {
                    ForEach(selected.prefix(40)) { pull in
                        HStack {
                            Text(pull.name).font(.callout).foregroundStyle(pull.rank == 5 ? .orange : pull.rank == 4 ? .purple : .primary)
                            Spacer()
                            Text(String(pull.time.prefix(10))).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 720, height: 600)
        .task {
            banner = banners.first?.id ?? ""
            let store = store, id = game.id
            pulls = await Task.detached { store.load(id) }.value
        }
    }

    private func refresh() async {
        guard let definition, let installPath = model.gameRecord(game.id)?.installPath else { failure = .noLink; return }
        loading = true; failure = nil
        defer { loading = false }
        guard let link = await Task.detached(operation: { WishHistory.cachedLink(installPath: installPath, definition: definition) }).value else {
            failure = .noLink; return
        }
        do {
            var merged = pulls
            for banner in banners {
                let known = Set(merged.lazy.filter { $0.banner == banner.id }.map(\.id))
                let fresh = try await WishHistory.fetch(link: link, family: definition.family, region: definition.region, banner: banner.id, known: known)
                merged = fresh + merged
            }
            merged.sort { $0.id > $1.id }
            pulls = merged
            try store.save(merged, for: game.id)
        } catch let error as WishHistory.Failure {
            failure = error
        } catch {
            failure = .server("")
        }
    }

    @ViewBuilder private func notice(_ failure: WishHistory.Failure) -> some View {
        let text = switch failure {
        case .noLink: String(localized: "Open the history screen in the game once, then press Refresh.")
        case .expired: String(localized: "The game's history link has expired. Open the history screen in the game again, then press Refresh.")
        case .server: String(localized: "HoYoverse didn't return the history. Try again later.")
        }
        Label(text, systemImage: "info.circle")
            .font(.callout)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.orange.opacity(0.2)), in: .rect(cornerRadius: 14, style: .continuous))
    }

    private func stat(_ value: Text, _ title: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            value.font(.title2.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 14, style: .continuous))
    }

    private func panel(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ScrollView { LazyVStack(spacing: 6) { content() } }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 18, style: .continuous))
    }
}
