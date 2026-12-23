// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

/// One button family for the whole app: the system's Liquid Glass buttons with the theme's tint.
/// The system draws the shape, hover, press and disabled looks and follows the control size.
struct MGButtonStyle: PrimitiveButtonStyle {
    enum Kind { case primary, secondary, destructive, icon }
    let kind: Kind

    @Environment(\.appTheme) private var theme

    private var accent: Color { theme.palette?.accent ?? .accentColor }

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        let button = Button(configuration)
        switch kind {
        case .primary:
            Button(role: configuration.role, action: configuration.trigger) {
                if let onAccent = theme.palette?.onAccent { configuration.label.foregroundStyle(onAccent) } else { configuration.label }
            }
            .buttonStyle(.glassProminent).buttonBorderShape(.capsule).tint(accent).labelStyle(ButtonLabelStyle())
        case .secondary: button.buttonStyle(.glass).buttonBorderShape(.capsule).labelStyle(ButtonLabelStyle())
        case .destructive: button.buttonStyle(.glass).buttonBorderShape(.capsule).foregroundStyle(.red).labelStyle(ButtonLabelStyle())
        case .icon: button.buttonStyle(.glass).buttonBorderShape(.circle).labelStyle(.iconOnly)
        }
    }
}

/// Keeps the symbol next to its text. The system's label reserves a wide symbol column, which
/// pushes the text off the button's center.
private struct ButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
        .fontWeight(.medium)
    }
}

extension PrimitiveButtonStyle where Self == MGButtonStyle {
    static var mgPrimary: MGButtonStyle { MGButtonStyle(kind: .primary) }
    static var mgSecondary: MGButtonStyle { MGButtonStyle(kind: .secondary) }
    static var mgDestructive: MGButtonStyle { MGButtonStyle(kind: .destructive) }
    static var mgIcon: MGButtonStyle { MGButtonStyle(kind: .icon) }
}

#Preview {
    Grid(horizontalSpacing: 16, verticalSpacing: 12) {
        ForEach([ControlSize.mini, .small, .regular, .large], id: \.self) { size in
            GridRow {
                Button("Primary", systemImage: "play.fill") {}.buttonStyle(.mgPrimary).controlSize(size)
                Button("Secondary") {}.buttonStyle(.mgSecondary).controlSize(size)
                Button("Delete", systemImage: "trash") {}.buttonStyle(.mgDestructive).controlSize(size)
                Button {} label: { Image(systemName: "ellipsis") }.buttonStyle(.mgIcon).controlSize(size)
                Button("Off") {}.buttonStyle(.mgSecondary).controlSize(size).disabled(true)
            }
        }
    }
    .padding(24)
}
