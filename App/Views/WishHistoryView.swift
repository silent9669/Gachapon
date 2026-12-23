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
    @State private var account: String?
    @State private var reading: String?
    @State private var refreshTask: Task<Void, Never>?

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
                    Button("Back", systemImage: "chevron.left") { showsHoYoLAB = false }.buttonStyle(.mgSecondary)
                    Spacer()
                    Text("HoYoLAB").font(.headline)
                    Spacer()
                    Button("Done") { dismiss() }.buttonStyle(.mgPrimary).keyboardShortcut(.defaultAction)
                }
                WebView(url: url).clipShape(.rect(cornerRadius: 14, style: .continuous))
            }
            .padding(20)
            .frame(width: 900, height: 680)
        } else {
            history
        }
    }

    private var family: GameFamily { definition?.family ?? .genshin }
    /// Accounts in the saved history, the one with the newest pull first.
    private var accounts: [String] {
        var seen: Set<String> = []
        return pulls.compactMap(\.uid).filter { seen.insert($0).inserted }
    }
    private var accountPulls: [WishHistory.Pull] {
        guard let account = account ?? accounts.first else { return pulls }
        return pulls.filter { $0.uid == account || $0.uid == nil }
    }
    private var visibleBanners: [WishHistory.Banner] {
        let used = Set(accountPulls.map(\.banner))
        return banners.filter { !$0.optional || used.contains($0.id) }
    }

    private var history: some View {
        let selected = accountPulls.filter { $0.banner == banner }
        let pity = WishHistory.pity(selected, family: family)
        let hardPity = banners.first { $0.id == banner }?.hardPity ?? 90
        let zzz = family == .zzz
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                GameAvatar(game: game, art: model.gameArt[game.id], size: 40)
                Text(Self.title(definition?.family)).font(.title2.weight(.semibold))
                Spacer()
                if loading {
                    ProgressView().controlSize(.small)
                    if let reading { Text(reading).font(.callout).foregroundStyle(.secondary) }
                }
                if accounts.count > 1 {
                    Picker("Account", selection: Binding(get: { account ?? accounts[0] }, set: { account = $0 })) {
                        ForEach(accounts, id: \.self) { Text(verbatim: $0).tag($0) }
                    }
                    .fixedSize()
                }
                if Self.hoyolabRecordURL(definition) != nil {
                    Button("HoYoLAB", systemImage: "globe") { showsHoYoLAB = true }
                        .buttonStyle(.mgSecondary)
                        .help("Open HoYoLAB's Signal Search records and sign in once")
                }
                Button("Refresh", systemImage: "arrow.clockwise") { refreshTask = Task { await refresh() } }
                    .buttonStyle(.mgSecondary)
                    .disabled(loading)
                    .help("Reads the history link the game saved after you opened its history screen")
            }
            Picker("Banner", selection: $banner) {
                ForEach(visibleBanners) { Text($0.name).tag($0.id) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if let failure { notice(failure) } else if pulls.isEmpty && !loading { notice(.noLink) }
            HStack(spacing: 12) {
                stat(Text(selected.count, format: .number), "Pulls")
                stat(Text(pity.fiveStars.count, format: .number), zzz ? "S-Ranks" : "5-Stars")
                stat(pity.average.map { Text($0, format: .number.precision(.fractionLength(1))) } ?? Text(verbatim: "–"), "Average Pity")
                stat(Text(verbatim: Self.fraction(pity.current, hardPity)), "Current Pity",
                    fraction: Double(pity.current) / Double(hardPity))
                stat(Text(verbatim: Self.fraction(pity.currentFour, 10)), zzz ? "A-Rank Pity" : "4-Star Pity",
                    fraction: Double(pity.currentFour) / 10)
            }
            HStack(alignment: .top, spacing: 16) {
                panel(zzz ? "S-Ranks" : "5-Stars") {
                    ForEach(pity.fiveStars, id: \.pull.id) { item in
                        row(item.pull, pity: item.pity, hardPity: hardPity)
                    }
                }
                panel("Recent Pulls") {
                    ForEach(selected) { pull in
                        row(pull, pity: pity.counts[pull.id], hardPity: WishHistory.stars(pull, family: family) == 5 ? hardPity : 10)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.mgPrimary).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .buttonBorderShape(.capsule)
        .frame(minWidth: 780, idealWidth: 880, maxWidth: .infinity, minHeight: 600, idealHeight: 700, maxHeight: .infinity)
        .task {
            banner = banners.first?.id ?? ""
            let store = store, id = game.id
            pulls = await Task.detached { store.load(id) }.value
        }
        .onDisappear { refreshTask?.cancel() }
    }

    private func refresh() async {
        guard let definition, let installPath = model.gameRecord(game.id)?.installPath else { failure = .noLink; return }
        loading = true; failure = nil
        defer { loading = false; reading = nil }
        let links = await Task.detached { WishHistory.cachedLinks(installPath: installPath, definition: definition) }.value
        guard !links.isEmpty else { failure = .noLink; return }
        // A newer page's key can be refused while an older history link still works.
        for link in links.prefix(3) {
            do {
                try await read(link, definition: definition)
                failure = nil
                return
            } catch WishHistory.Failure.expired {
                failure = .expired
            } catch let error as WishHistory.Failure {
                failure = error
                return
            } catch {
                if !Task.isCancelled { failure = .server("") }
                return
            }
        }
    }

    /// Reads every banner, saving after each one so a later failure keeps what was read.
    private func read(_ link: URL, definition: GameDefinition) async throws {
        for banner in banners {
            reading = String(localized: banner.name)
            let known = Set(pulls.lazy.filter { $0.banner == banner.id }.map(\.id))
            let fresh: [WishHistory.Pull]
            do {
                fresh = try await WishHistory.fetch(link: link, family: definition.family, region: definition.region, banner: banner.id, known: known)
            } catch let failure as WishHistory.Failure where banner.optional && failure != .expired {
                continue
            }
            guard !fresh.isEmpty else { continue }
            pulls = WishHistory.merge(fresh, into: pulls, family: definition.family)
            account = fresh.first?.uid
            let store = store, saved = pulls, id = game.id
            try? await Task.detached { try store.save(saved, for: id) }.value
        }
    }

    @ViewBuilder private func notice(_ failure: WishHistory.Failure) -> some View {
        let text = switch failure {
        case .noLink: String(localized: "Open the history screen in the game once, then press Refresh.")
        case .expired: String(localized: "The game's history link has expired. Open the history screen in the game again, then press Refresh.")
        case .rateLimited: String(localized: "HoYoverse is limiting requests. Wait a minute, then press Refresh.")
        case .server: String(localized: "HoYoverse didn't return the history. Try again later.")
        }
        Label(text, systemImage: "info.circle")
            .font(.callout)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(.orange.opacity(0.2)), in: .rect(cornerRadius: 14, style: .continuous))
    }

    /// A count out of its guarantee; numbers only, so nothing to translate.
    private static func fraction(_ count: Int, _ limit: Int) -> String { "\(count.formatted()) / \(limit.formatted())" }

    /// Green early, orange past soft pity, red close to the guarantee.
    private static func pityColor(_ fraction: Double) -> Color {
        fraction < 0.6 ? .green : fraction < 0.85 ? .orange : .red
    }

    private func row(_ pull: WishHistory.Pull, pity: Int?, hardPity: Int) -> some View {
        let stars = WishHistory.stars(pull, family: family)
        return HStack(spacing: 8) {
            Text(pull.name)
                .font(.callout.weight(stars >= 4 ? .semibold : .regular))
                .foregroundStyle(stars == 5 ? .orange : stars == 4 ? .purple : .primary)
                .lineLimit(1)
            Spacer()
            if let pity {
                Text(pity, format: .number).font(.caption.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Self.pityColor(Double(pity) / Double(hardPity)).opacity(0.25), in: .capsule)
            }
            Text(String(pull.time.prefix(16))).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func stat(_ value: Text, _ title: LocalizedStringKey, fraction: Double? = nil) -> some View {
        VStack(spacing: 4) {
            value.font(.title2.weight(.semibold)).monospacedDigit()
            Text(title).font(.caption).foregroundStyle(.secondary)
            // Every card keeps the bar's space so values line up.
            ProgressView(value: min(fraction ?? 0, 1)).tint(Self.pityColor(fraction ?? 0)).padding(.horizontal, 12)
                .opacity(fraction == nil ? 0 : 1)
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
