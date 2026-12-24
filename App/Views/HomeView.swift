// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import LauncherCore
import SwiftUI

/// Home on one screen: the focused game's key art beside four cards — play time, activity, codes
/// and pull history. The cards are monochrome; the games' own icons are the color.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    /// The shared art cache: the spotlight's key art loads through it.
    let images: ArtImageCache
    @State private var codesGame: String?
    @State private var historyGame: String?
    @State private var showsHistory: LauncherGame?

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 16) {
                HomeSpotlight(page: $page, images: images)
                    .frame(width: max(360, (proxy.size.width - 40) * 0.36))
                Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                    GridRow {
                        HomeCard("Play Time") { PlayTimeCard() }
                        HomeCard("Activity") { ActivityCard(page: $page) }
                    }
                    GridRow {
                        HomeCard("Codes") { CodesCard(selection: $codesGame) } accessory: {
                            CodesAccessory(selection: codesGame)
                        }
                        HomeCard(historyTitle) { HistoryCard(selection: $historyGame, opened: showsHistory == nil) } accessory: {
                            if let game = HistoryCard.games(model).selected(historyGame) {
                                iconButton("Open", symbol: "arrow.up.left.and.arrow.down.right") { showsHistory = game }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .pageBackground()
        .themedSurface()
        .navigationTitle("Home")
        .task(id: keyArtURLs) { images.warm(keyArtURLs, portrait: true) }
        .task { await model.redeemCodes.refresh() }
        .sheet(item: $showsHistory) { WishHistoryView(game: $0) }
    }

    private var historyTitle: Text {
        Text(verbatim: WishHistoryView.title(HistoryCard.games(model).selected(historyGame).flatMap { GameDefinition.find($0.id)?.family }))
    }

    /// Every visible game's key art: the first background slide with an image, in server order.
    private var keyArtURLs: [URL] {
        model.visibleGames.compactMap { game in
            model.gameArt[game.id]?.backgrounds.first { $0.image != nil }?.image
        }
    }
}

/// A titled Liquid Glass card that fills its share of the row.
private struct HomeCard<Content: View, Accessory: View>: View {
    let title: Text
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory

    init(_ title: Text, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title; self.content = content(); self.accessory = accessory()
    }
    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.init(Text(title), content: content, accessory: accessory)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                title.font(.headline).lineLimit(1)
                Spacer()
                accessory
            }
            .frame(height: 24)
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
    }
}

@MainActor private func iconButton(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
    Button(title, systemImage: symbol, action: action)
        .buttonStyle(.mgIcon)
        .controlSize(.small)
        .help(title)
}

private extension [LauncherGame] {
    /// The picked game, else the first.
    func selected(_ id: String?) -> LauncherGame? { first { $0.id == id } ?? first }
}

private func duration(_ seconds: TimeInterval) -> String {
    Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
}

/// The week's total against the week before, a bar per day, and the time in each game.
private struct PlayTimeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.calendar) private var calendar

    var body: some View {
        let stats = playTime.stats(calendar: calendar)
        let shares = stats.shares(days: 7).compactMap { share in model.visibleGames.first { $0.id == share.game }.map { ($0, share.seconds) } }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                CountUpDuration(seconds: stats.total(days: 7)).font(.title.weight(.bold))
                if let trend = stats.weekTrend() {
                    Label { Text(abs(trend), format: .percent.precision(.fractionLength(0))) } icon: { Image(systemName: trend < 0 ? "arrow.down" : "arrow.up") }
                        .labelStyle(.titleAndIcon)
                        .font(.callout.weight(.medium)).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            DailyBars(stats: stats, days: 7).frame(maxHeight: .infinity)
            HStack(spacing: 12) {
                ForEach(shares.prefix(3), id: \.0.id) { game, seconds in
                    HStack(spacing: 6) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 22)
                        Text(duration(seconds)).font(.caption.weight(.medium)).monospacedDigit().lineLimit(1)
                    }
                    .help(game.name)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel([game.name, duration(seconds)].formatted(.list(type: .and, width: .narrow)))
                }
            }
            .frame(height: 22)
        }
    }
}

/// Game icons as a row of toggles; a badge counts what's new.
private struct GamePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.motionReduced) private var reduced
    let games: [LauncherGame]
    @Binding var selection: String?
    var badge: (LauncherGame) -> Int = { _ in 0 }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(games) { game in
                let selected = game.id == games.selected(selection)?.id, count = badge(game)
                Button { withAnimation(reduced ? nil : .snappy) { selection = game.id } } label: {
                    HStack(spacing: 6) {
                        GameAvatar(game: game, art: model.gameArt[game.id], size: 22)
                        if count > 0 { Text(count, format: .number).font(.caption.bold()).monospacedDigit() }
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 30)
                    .background(.primary.opacity(selected ? 0.14 : 0), in: .capsule)
                    .opacity(selected ? 1 : 0.6)
                    .contentShape(.capsule)
                }
                .buttonStyle(.mgPlain)
                .help(game.name)
                .accessibilityLabel(game.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

@MainActor private func redeem(_ code: RedeemCode, _ definition: GameDefinition, _ model: AppModel) {
    model.redeemCodes.markSeen(code.code)
    if let url = GameLinks.redeem(definition, code: code.code) { NSWorkspace.shared.open(url) }
}

/// One game's codes newest first: new ones (added this week and not opened) are marked; a click
/// opens the official redemption page with the code filled in.
private struct CodesCard: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: String?

    static func games(_ model: AppModel) -> [LauncherGame] {
        model.visibleGames.filter { GameDefinition.find($0.id).flatMap { GameLinks.redeem($0) } != nil }
    }

    var body: some View {
        let games = Self.games(model)
        if let definition = games.selected(selection).flatMap({ GameDefinition.find($0.id) }) {
            let codes = model.redeemCodes.codes[definition.family] ?? []
            VStack(alignment: .leading, spacing: 10) {
                GamePicker(games: games, selection: $selection) { game in
                    GameDefinition.find(game.id).map { model.redeemCodes.newCount($0.family) } ?? 0
                }
                if codes.isEmpty {
                    Text("No active codes").foregroundStyle(.secondary).font(.callout)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(codes, id: \.code) { code in
                                CodeRow(code: code, isNew: model.redeemCodes.isNew(code)) { redeem(code, definition, model) }
                            }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .clipShape(.rect(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }
}

private struct CodesAccessory: View {
    @Environment(AppModel.self) private var model
    let selection: String?

    var body: some View {
        if let url = CodesCard.games(model).selected(selection).flatMap({ GameDefinition.find($0.id) }).flatMap({ GameLinks.checkIn($0) }) {
            iconButton("Daily Check-In", symbol: "calendar.badge.checkmark") { NSWorkspace.shared.open(url) }
        }
        iconButton("Refresh", symbol: "arrow.clockwise") { Task { await model.redeemCodes.refresh(force: true) } }.uiSound(.refresh)
    }
}

/// How far each banner of one game is from its guarantee, from the saved history.
private struct HistoryCard: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: String?
    /// Turns true when the history window closes, which may have read new pulls.
    let opened: Bool
    @State private var pulls: [WishHistory.Pull] = []

    private struct Source: Equatable {
        let game: String?
        let opened: Bool
    }

    static func games(_ model: AppModel) -> [LauncherGame] {
        model.visibleGames.filter { GameDefinition.find($0.id).map { !WishHistory.banners($0.family).isEmpty } ?? false }
    }

    var body: some View {
        let games = Self.games(model), game = games.selected(selection)
        VStack(alignment: .leading, spacing: 10) {
            GamePicker(games: games, selection: $selection)
            if let family = game.flatMap({ GameDefinition.find($0.id)?.family }) {
                VStack(spacing: 0) {
                    ForEach(WishHistory.banners(family).filter { !$0.optional }) { banner in
                        row(banner, WishHistory.pity(pulls.filter { $0.banner == banner.id }, family: family))
                            .frame(maxHeight: .infinity)
                    }
                }
            }
        }
        .task(id: Source(game: game?.id, opened: opened)) {
            guard let id = game?.id else { return }
            let store = WishHistoryStore(folder: model.paths.root.appendingPathComponent("WishHistory", isDirectory: true))
            let saved = await Task.detached { store.load(id) }.value
            guard !Task.isCancelled else { return }
            // The account with the newest pull, as the history window opens on.
            let account = saved.first { $0.uid != nil }?.uid
            pulls = saved.filter { $0.uid == nil || $0.uid == account }
        }
    }

    private func row(_ banner: WishHistory.Banner, _ pity: WishHistory.Pity) -> some View {
        let known = pulls.contains { $0.banner == banner.id }
        let fraction = min(1, Double(pity.current) / Double(banner.hardPity))
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text(banner.name).lineLimit(1)
                if let last = pity.fiveStars.first {
                    Text(verbatim: last.pull.name).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(verbatim: known ? WishHistoryView.fraction(pity.current, banner.hardPity) : "– / \(banner.hardPity.formatted())")
                    .monospacedDigit().foregroundStyle(known ? .primary : .secondary)
            }
            .font(.callout)
            Capsule().fill(.primary.opacity(0.08))
                .overlay(alignment: .leading) {
                    GeometryReader { proxy in Capsule().fill(Color(nsColor: .textColor)).frame(width: proxy.size.width * fraction) }
                }
                .frame(height: 4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// One code: a "New" mark, the code, then Copy and Redeem.
private struct CodeRow: View {
    let code: RedeemCode
    let isNew: Bool
    let redeem: () -> Void
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: code.code).font(.callout.monospaced().weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            if isNew {
                Circle().fill(Color(nsColor: .textColor)).frame(width: 6, height: 6).accessibilityLabel("New").help("New")
            }
            Spacer(minLength: 4)
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code.code, forType: .string)
                copied = true
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc").contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.mgIcon)
            .uiSound(.copy)
            .help("Copy")
            .accessibilityLabel("Copy")
            Button(action: redeem) { Image(systemName: "arrow.up.forward.app") }
                .buttonStyle(.mgIcon)
                .help("Redeem Code")
                .accessibilityLabel("Redeem Code")
        }
        .controlSize(.small)
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(minHeight: 32)
        // The buttons are the glass; the row under them stays flat.
        .background(.quaternary.opacity(0.5), in: .capsule)
    }
}

/// The days played, the streaks, then anything that needs doing.
private struct ActivityCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.calendar) private var calendar
    @Binding var page: Page
    @State private var optimizing: LauncherGame?

    private struct Item: Identifiable {
        let id: String
        let symbol: String
        let title: Text
        /// nil opens Optimize, or installs Gachapon's own update.
        let target: Page?
    }

    private var items: [Item] {
        var items: [Item] = []
        if let version = model.readyUpdateVersion {
            items.append(Item(id: "gachapon", symbol: "arrow.down.app.fill", title: Text("\(Brand.appName): Update to \(version)"), target: nil))
        }
        for game in model.visibleGames {
            if case .updateAvailable(_, let to) = model.games[game.id]?.status {
                items.append(Item(id: "update-\(game.id)", symbol: "arrow.down.circle.fill",
                    title: Text("\(game.name): Update to \(to)"), target: .game(game.id)))
            }
        }
        if !model.runtimesReady {
            items.append(Item(id: "deps", symbol: "shippingbox.fill", title: Text("Dependencies"), target: .tool(.dependencies)))
        }
        for id in model.availableRuntimeUpdates {
            guard let row = model.rows.first(where: { $0.id == id }) else { continue }
            items.append(Item(id: "update-\(id)", symbol: "shippingbox.fill",
                title: Text("\(row.kindName): Update to \(DependencyText.shortName(row))"), target: .tool(.dependencies)))
        }
        for game in model.slowGames {
            items.append(Item(id: "optimize-\(game.id)", symbol: "wand.and.sparkles",
                title: Text(verbatim: "\(game.name): \(String(localized: "Optimize"))"), target: nil))
        }
        return items
    }

    var body: some View {
        let stats = playTime.stats(calendar: calendar), items = items
        VStack(alignment: .leading, spacing: 10) {
            ActivityHeatmap(stats: stats).layoutPriority(1)
            HStack(spacing: 14) {
                fact(days(stats.currentStreak()), "Streak")
                fact(days(stats.longestStreak()), "Longest")
            }
            if !items.isEmpty {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(items) { item in
                            Button { if let target = item.target { page = target } else if item.id == "gachapon" { model.installReadyUpdate() } else { optimizing = model.visibleGames.first { item.id == "optimize-\($0.id)" } } } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: item.symbol).foregroundStyle(.secondary)
                                    item.title.lineLimit(1)
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                                }
                                .font(.callout)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.mgPlain)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .sheet(item: $optimizing) { OptimizeSheet(game: $0) }
    }

    private func days(_ count: Int) -> String {
        Duration.seconds(Double(count) * 86_400).formatted(.units(allowed: [.days], width: .abbreviated))
    }

    private func fact(_ value: String, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 5) {
            Text(title).foregroundStyle(.secondary)
            Text(value).fontWeight(.semibold).monospacedDigit()
        }
        .font(.callout)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
