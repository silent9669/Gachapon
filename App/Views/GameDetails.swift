// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import HoYoPlayAPI
import Launch
import RuntimeManager
import SwiftUI

/// One titled panel in the details strip: fixed-height rows separated by hairlines
/// inside a shared themed surface, so settings, playtime and version read as one family.
struct StripPanel<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 0, content: content)
                .themedCard(radius: 12)
        }
    }
}

/// A hairline under a panel row, inset to the label's leading edge.
private struct PanelHairline: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.08))
            .frame(height: 0.5)
            .padding(.leading, 12)
    }
}

/// A panel row with a label on the left and a control sharing the right edge:
/// toggles end at the same x as the segmented pickers' trailing segment.
struct PanelRow<Label: View, Control: View>: View {
    var height: CGFloat = 26
    var hairline = true
    @ViewBuilder var label: () -> Label
    @ViewBuilder var control: () -> Control

    var body: some View {
        HStack(spacing: 8) {
            label()
            Spacer(minLength: 8)
            control()
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .frame(height: height)
        .overlay(alignment: .bottom) {
            if hairline { PanelHairline() }
        }
    }
}

/// A full-width panel row for content that is not a label–control pair
/// (the load meter, the calendar, an action button).
struct PanelContent<Content: View>: View {
    var height: CGFloat? = nil
    var hairline = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        Group {
            if let height {
                content().frame(height: height)
            } else {
                content()
                    .padding(.vertical, 6)
            }
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            if hairline { PanelHairline() }
        }
    }
}

/// The details under a game's hero, kept within the strip's fixed budget so the page never
/// scrolls at the contract window sizes: settings, period playtime with its calendar,
/// and version with its highlights link and newest post. Three equal columns down to
/// 860 pt of content width, two below that with the extra rows dropped before clips.
struct GameDetails: View {
    @Environment(AppModel.self) private var model
    let game: LauncherGame
    /// The shared art cache — the version card's key art comes from the same
    /// preloaded slide set as the hero.
    let images: ArtImageCache
    /// At least 860 pt of content width: three columns. Below: two, with the
    /// version card dropped before anything clips.
    let wide: Bool

    private var installed: Bool {
        switch model.games[game.id]?.status {
        case .installed, .updateAvailable: true
        default: false
        }
    }

    private var tag: String? {
        switch model.games[game.id]?.status {
        case .installed(let tag): tag
        case .updateAvailable(let from, _): from
        default: nil
        }
    }

    private var canCheck: Bool {
        installed && model.games[game.id]?.activity == nil && !model.isGameOperationRunning
            && model.gameUpdateCheck[game.id] != .checking
    }

    /// The first background slide, in server order, that carries version highlights:
    /// its key art illustrates the card and its link is the card's destination.
    private var highlightSlide: GameBackground? {
        model.gameArt[game.id]?.backgrounds.first { $0.highlights != nil }
    }

    /// This game's newest post. HoYoPlay returns posts newest-first and `date` is
    /// display text, so the newest is simply the first row.
    private var newestPost: GameEvent? {
        model.gameEvents[game.id]?.first
    }

    /// The card's destination: the highlights page, or the post when there is none.
    private var cardLink: URL? { highlightSlide?.highlights?.link ?? newestPost?.link }

    @ViewBuilder private var settingsColumn: some View {
        Group {
            if installed { GameSettingsSections(game: game) }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Settings take two thirds; the version card the rest. Narrow windows stack them.
    var body: some View {
        Group {
            if wide {
                HStack(alignment: .top, spacing: 16) {
                    settingsColumn.frame(maxWidth: .infinity).layoutPriority(2)
                    versionColumn.frame(maxWidth: 360)
                }
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    settingsColumn
                    versionPanel(showPost: false)
                }
            }
        }
    }

    /// The version panel: the installed tag with Check for Updates, the version's
    /// highlights link and this game's single newest post, all inside one panel
    /// so the column keeps its budget at every strip width.
    private var versionColumn: some View {
        versionPanel(showPost: true)
            .frame(maxWidth: .infinity, alignment: .top)
    }

    /// The installed tag or status with Check for Updates as the shared trailing
    /// control, then the LatestCard carrying the newest post — the same row Home
    /// shows in its Latest section.
    private func versionPanel(showPost: Bool) -> some View {
        StripPanel(title: "Version") {
            PanelRow(height: 28, hairline: showPost && cardLink != nil) {
                HStack(spacing: 8) {
                    Text("Installed")
                    if let tag {
                        Text(verbatim: tag)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    } else if let line = model.statusSubtitle(for: game) {
                        Text(line)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } control: {
                HStack(spacing: 8) {
                    updateCheckResult
                    if installed {
                        Button("Check for Updates") { model.checkForGameUpdate(game.id) }
                            .buttonStyle(.mgSecondary)
                            .disabled(!canCheck)
                            .gamepadTarget("check-updates") { if canCheck { model.checkForGameUpdate(game.id) } }
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
            }
            if showPost, cardLink != nil {
                PanelContent(height: 56, hairline: false) {
                    // The date is the card's second trailing item.
                    LatestCard(art: highlightSlide?.image, title: String(localized: "Version highlights"),
                        subtitle: newestPost?.title, date: newestPost?.date,
                        link: cardLink, images: images)
                }
            }
        }
    }

    @ViewBuilder private var updateCheckResult: some View {
        switch model.gameUpdateCheck[game.id] {
        case .checking: ProgressView().controlSize(.small)
        case .upToDate: Label("Up to date", systemImage: "checkmark.circle.fill").foregroundStyle(.secondary).labelStyle(.iconOnly)
        case .failed(let error): Text(error.userMessage).font(.caption).foregroundStyle(.secondary)
        case .updateAvailable, nil: EmptyView()
        }
    }
}

