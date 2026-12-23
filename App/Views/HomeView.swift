// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import LauncherCore
import SwiftUI

/// Home on one screen: the console-style spotlight on top, then three glass cards —
/// today's play, the daily check-in and codes, and what needs attention with the streak.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    /// The shared art cache: the spotlight's key art loads through it.
    let images: ArtImageCache

    var body: some View {
        VStack(spacing: 16) {
            HomeSpotlight(page: $page, images: images)
            HStack(alignment: .top, spacing: 16) {
                HomeCard("Today") { TodayCard() }
                HomeCard("Redeem Code") { CodesCard() } accessory: {
                    Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.redeemCodes.refresh(force: true) } }
                        .buttonStyle(.mgIcon)
                        .controlSize(.small)
                }
                HomeCard("Activity") { StreakCard(page: $page) }
            }
            .frame(height: 236)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity)
        .pageBackground()
        .themedSurface()
        .navigationTitle("Home")
        .task(id: keyArtURLs) { images.warm(keyArtURLs) }
        .task { await model.redeemCodes.refresh() }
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
    let title: LocalizedStringKey
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.title = title; self.content = content(); self.accessory = accessory()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                accessory
            }
            content
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24, style: .continuous))
    }
}

/// Today's total and timeline, then this week's bars.
private struct TodayCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.calendar) private var calendar

    var body: some View {
        let stats = playTime.stats(calendar: calendar)
        VStack(alignment: .leading, spacing: 10) {
            CountUpDuration(seconds: stats.dailyTotals(days: 1).first?.seconds ?? 0)
                .font(.title.weight(.bold))
            DayTimeline(segments: stats.daySegments(), games: model.visibleGames)
            DailyBars(stats: stats, games: model.visibleGames, days: 7)
                .frame(maxHeight: .infinity)
        }
    }
}

/// Pick a game by its avatar, then its codes newest first: new ones (added this week and
/// not opened) are marked; a click opens the official redemption page with the code filled in.
private struct CodesCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.motionReduced) private var reduced
    @State private var selectedID: String?
    @State private var showsAll = false

    private var games: [(LauncherGame, GameDefinition)] {
        model.visibleGames.compactMap { game in
            GameDefinition.find(game.id).flatMap { GameLinks.redeem($0) == nil ? nil : (game, $0) }
        }
    }

    var body: some View {
        let games = games
        if let (game, definition) = games.first(where: { $0.0.id == selectedID }) ?? games.first {
            let codes = model.redeemCodes.codes[definition.family] ?? []
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    // Avatar pills: the selected game is filled, a badge counts its new codes.
                    ForEach(games, id: \.0.id) { candidate, family in
                        let selected = candidate.id == game.id
                        let count = model.redeemCodes.newCount(family.family)
                        Button { withAnimation(reduced ? nil : .snappy) { selectedID = candidate.id } } label: {
                            HStack(spacing: 6) {
                                GameAvatar(game: candidate, art: model.gameArt[candidate.id], size: 22)
                                if count > 0 {
                                    Text(count, format: .number).font(.caption.bold()).monospacedDigit()
                                }
                            }
                            .padding(.horizontal, 6)
                            .frame(height: 30)
                            .background(selected ? AnyShapeStyle(candidate.tint.opacity(0.45)) : AnyShapeStyle(.clear), in: .capsule)
                            .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .help(candidate.name)
                        .accessibilityLabel(candidate.name)
                    }
                    Spacer(minLength: 4)
                    moreButton(codes, definition)
                    if let url = GameLinks.checkIn(definition) {
                        Button("Check In", systemImage: "calendar.badge.checkmark") { NSWorkspace.shared.open(url) }
                            .buttonStyle(.mgSecondary)
                            .controlSize(.small)
                            .help("Daily Check-In")
                    }
                }
                ForEach(codes.prefix(3), id: \.code) { code in
                    CodeRow(code: code, isNew: model.redeemCodes.isNew(code)) { redeem(code, definition) }
                }
                if codes.isEmpty {
                    Text("No active codes").foregroundStyle(.secondary).font(.callout)
                }
            }
        }
    }

    @ViewBuilder private func moreButton(_ codes: [RedeemCode], _ definition: GameDefinition) -> some View {
                if codes.count > 3 {
                    Button { showsAll = true } label: { Text(codes.count - 3, format: .number.sign(strategy: .always())) }
                        .buttonStyle(.mgSecondary)
                        .help("More codes")
                        .controlSize(.small)
                        .popover(isPresented: $showsAll) {
                            VStack(spacing: 6) {
                                ForEach(codes.dropFirst(3), id: \.code) { code in
                                    CodeRow(code: code, isNew: model.redeemCodes.isNew(code)) { redeem(code, definition) }
                                }
                            }
                            .padding(12)
                            .frame(width: 320)
                        }
                }
    }

    private func redeem(_ code: RedeemCode, _ definition: GameDefinition) {
        model.redeemCodes.markSeen(code.code)
        if let url = GameLinks.redeem(definition, code: code.code) { NSWorkspace.shared.open(url) }
    }
}

/// One code: a "New" mark, the code and the day it was added, then Copy and Redeem.
private struct CodeRow: View {
    let code: RedeemCode
    let isNew: Bool
    let redeem: () -> Void
    @State private var copied = false

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: code.code).font(.callout.monospaced().weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            if isNew {
                Text("New").font(.caption2.bold()).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2).background(.orange, in: .capsule)
            }
            Spacer(minLength: 4)
            if let added = code.added {
                Text(added, format: .dateTime.day().month(.abbreviated)).font(.caption).foregroundStyle(.secondary)
            }
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(code.code, forType: .string)
                copied = true
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc").contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.mgIcon)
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

/// The current streak, then anything that needs doing — or a calm "All set".
private struct StreakCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.calendar) private var calendar
    @Binding var page: Page
    @State private var optimizing: LauncherGame?

    private struct Item: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
        let title: Text
        /// nil opens Optimize, or installs Gachapon's own update.
        let target: Page?
    }

    private var items: [Item] {
        var items: [Item] = []
        if let version = model.readyUpdateVersion {
            items.append(Item(id: "gachapon", symbol: "arrow.down.app.fill", tint: .green, title: Text("\(Brand.appName): Update to \(version)"), target: nil))
        }
        for game in model.visibleGames {
            if case .updateAvailable(_, let to) = model.games[game.id]?.status {
                items.append(Item(id: "update-\(game.id)", symbol: "arrow.down.circle.fill", tint: .blue,
                    title: Text("\(game.name): Update to \(to)"), target: .game(game.id)))
            }
        }
        if !model.runtimesReady {
            items.append(Item(id: "deps", symbol: "shippingbox.fill", tint: .orange, title: Text("Dependencies"), target: .tool(.dependencies)))
        }
        for id in model.availableRuntimeUpdates {
            guard let row = model.rows.first(where: { $0.id == id }) else { continue }
            items.append(Item(id: "update-\(id)", symbol: "shippingbox.fill", tint: .blue,
                title: Text("\(row.kindName): Update to \(DependencyText.name(row))"), target: .tool(.dependencies)))
        }
        for game in model.slowGames {
            items.append(Item(id: "optimize-\(game.id)", symbol: "wand.and.sparkles", tint: .purple,
                title: Text(verbatim: "\(game.name): \(String(localized: "Optimize"))"), target: nil))
        }
        return items
    }

    var body: some View {
        let stats = playTime.stats(calendar: calendar)
        VStack(alignment: .leading, spacing: 12) {
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
                GridRow {
                    fact("flame.fill", .orange, Text(days(stats.currentStreak())), "Streak")
                    fact("trophy.fill", .yellow, Text(days(stats.longestStreak())), "Longest")
                }
                GridRow {
                    fact("timer", .blue, Text(hours(stats.averageSession())), "Average")
                    fact("play.circle.fill", .green, Text(stats.launchCount(), format: .number), "Launches")
                }
            }
            if items.isEmpty {
                Label("All set", systemImage: "checkmark.seal.fill").foregroundStyle(.green).font(.callout)
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(items) { item in
                            Button { if let target = item.target { page = target } else if item.id == "gachapon" { model.installReadyUpdate() } else { optimizing = model.visibleGames.first { item.id == "optimize-\($0.id)" } } } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: item.symbol).foregroundStyle(item.tint)
                                    item.title.lineLimit(1)
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                                }
                                .font(.callout)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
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

    private func hours(_ seconds: TimeInterval?) -> String {
        seconds.map { Duration.seconds($0).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)) } ?? "—"
    }

    private func fact(_ symbol: String, _ tint: Color, _ value: Text, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.title3).foregroundStyle(tint).frame(width: 26)
            VStack(alignment: .leading, spacing: 0) {
                value.font(.title3.weight(.bold)).monospacedDigit()
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DayTimeline: View {
    let segments: [PlayStats.DaySegment]
    let games: [LauncherGame]

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Capsule()
                            .fill(games.first { $0.id == segment.game }?.tint ?? .accentColor)
                            .frame(width: max(3, proxy.size.width * (segment.end - segment.start)))
                            .offset(x: proxy.size.width * segment.start)
                    }
                }
            }
            .frame(height: 10)
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text(Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now, format: .dateTime.hour())
                    if hour != 18 { Spacer() }
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Today's play sessions"))
    }
}
