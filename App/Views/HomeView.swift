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
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
                HomeCard("Streak") { StreakCard(page: $page) }
            }
            .frame(height: 230)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: 1240, maxHeight: .infinity, alignment: .top)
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
                .frame(height: 70)
        }
    }
}

/// Each Global game's check-in and its active codes; new codes carry a dot.
private struct CodesCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(model.visibleGames) { game in
                    if let definition = GameDefinition.find(game.id), let checkIn = GameLinks.checkIn(definition) {
                        let codes = model.redeemCodes.codes[definition.family] ?? []
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                GameAvatar(game: game, art: model.gameArt[game.id], size: 24)
                                    .help(game.name)
                                    .accessibilityLabel(game.name)
                                Spacer()
                                Button("Daily Check-In", systemImage: "calendar.badge.checkmark") { NSWorkspace.shared.open(checkIn) }
                                    .buttonStyle(.glass)
                                    .controlSize(.small)
                            }
                            if !codes.isEmpty {
                                CodeChips(codes: codes, isNew: model.redeemCodes.isNew) { code in
                                    model.redeemCodes.markSeen(code)
                                    if let url = GameLinks.redeem(definition, code: code) { NSWorkspace.shared.open(url) }
                                }
                            }
                        }
                    }
                }
            }
        }
        .scrollIndicators(.never)
    }
}

/// The current streak, then anything that needs doing — or a calm "All set".
private struct StreakCard: View {
    @Environment(AppModel.self) private var model
    @Environment(PlayTimeStore.self) private var playTime
    @Environment(\.calendar) private var calendar
    @Binding var page: Page

    private struct Item: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
        let title: Text
        let target: Page
    }

    private var items: [Item] {
        var items: [Item] = []
        for game in model.visibleGames {
            if case .updateAvailable(_, let to) = model.games[game.id]?.status {
                items.append(Item(id: "update-\(game.id)", symbol: "arrow.down.circle.fill", tint: .blue,
                    title: Text("\(game.name): Update to \(to)"), target: .game(game.id)))
            }
        }
        if !model.runtimesReady {
            items.append(Item(id: "deps", symbol: "shippingbox.fill", tint: .orange, title: Text("Dependencies"), target: .tool(.dependencies)))
        }
        return items
    }

    var body: some View {
        let stats = playTime.stats(calendar: calendar)
        VStack(alignment: .leading, spacing: 10) {
            Text(Duration.seconds(Double(stats.currentStreak()) * 86_400).formatted(.units(allowed: [.days], width: .abbreviated)))
                .font(.title.weight(.bold))
                .monospacedDigit()
            if items.isEmpty {
                Label("All set", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            } else {
                ForEach(items) { item in
                    Button { page = item.target } label: {
                        HStack(spacing: 8) {
                            Image(systemName: item.symbol).foregroundStyle(item.tint)
                            item.title.lineLimit(1)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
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
