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
    let title: LocalizedStringKey?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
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


