// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import AppKit
import SwiftUI

/// Slides in at the top of the window when an update is ready, one at a time.
struct UpdateBanner: View {
    @Environment(AppModel.self) private var model
    @Binding var page: Page
    /// Closed versions, newest last, one per line.
    @AppStorage("closedUpdateNotices") private var closed = ""

    private var notice: UpdateNotice? {
        let hidden = Set(closed.split(separator: "\n").map(String.init))
        return model.updateNotices.first { notice in
            // Dependencies shows its own updates.
            if case .dependency = notice, page == .tool(.dependencies) { return false }
            return !hidden.contains(notice.id)
        }
    }

    var body: some View {
        VStack {
            if let notice {
                banner(notice)
                    .id(notice.id)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .onAppear {
                        UISound.play(.finish)
                        AccessibilityNotification.Announcement(title(notice)).post()
                    }
            }
        }
        .motionAnimation(.smooth(duration: 0.35), value: notice)
    }

    private func banner(_ notice: UpdateNotice) -> some View {
        HStack(spacing: 12) {
            icon(notice).frame(width: 32, height: 32)
            Text(verbatim: title(notice)).font(.callout.weight(.semibold)).lineLimit(2)
                .frame(maxWidth: 300, alignment: .leading)
                .fixedSize(horizontal: true, vertical: true)
            Button("Update") { update(notice) }.buttonStyle(.mgPrimary)
            Button("Close", systemImage: "xmark") { close(notice) }
                .buttonStyle(.mgIcon).controlSize(.small).uiSound(.close).help("Close")
        }
        .padding(.leading, 14).padding(.trailing, 12).padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 5)
    }

    @ViewBuilder private func icon(_ notice: UpdateNotice) -> some View {
        switch notice {
        case .app: Image(nsImage: NSApp.applicationIconImage).resizable()
        case .game(let id, _):
            if let game = model.visibleGames.first(where: { $0.id == id }) { GameAvatar(game: game, art: model.gameArt[id], size: 32) }
        case .dependency: Image(systemName: "shippingbox.fill").font(.title2).foregroundStyle(.secondary)
        }
    }

    private func title(_ notice: UpdateNotice) -> String {
        switch notice {
        case .app(let version): String(localized: "\(Brand.appName): Update to \(version)")
        case .game(let id, let version):
            String(localized: "\(model.visibleGames.first { $0.id == id }?.name ?? id): Update to \(version)")
        case .dependency(let id):
            if let row = model.rows.first(where: { $0.id == id }) { String(localized: "\(row.kindName): Update to \(DependencyText.shortName(row))") } else { id }
        }
    }

    private func update(_ notice: UpdateNotice) {
        switch notice {
        case .app: model.installReadyUpdate()
        // The game's own page confirms the download and its size.
        case .game(let id, _): close(notice); page = .game(id)
        case .dependency(let id): page = .tool(.dependencies); model.useRuntimeVersion(id)
        }
    }

    private func close(_ notice: UpdateNotice) {
        closed = (closed.split(separator: "\n").map(String.init) + [notice.id]).suffix(40).joined(separator: "\n")
    }
}
