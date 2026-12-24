// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

// macOS draws small pop-up buttons, segments and switches flat inside a glass card. These are the
// same controls on Liquid Glass, with a sound and a controller target like every button.

/// A choice from a list: a dropdown, or a row of segments.
struct GlassPicker<Value: Hashable>: View {
    enum Style { case menu, segmented }
    @Environment(\.labelsVisibility) private var labels
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appTheme) private var theme
    @Environment(\.motionReduced) private var reduced
    /// Glass loses its tint in an inactive window, so white text on it would fade out.
    @Environment(\.appearsActive) private var active
    @Namespace private var thumb
    let title: LocalizedStringKey
    @Binding var selection: Value
    let options: [(value: Value, name: String)]
    let style: Style

    init(_ title: LocalizedStringKey, selection: Binding<Value>, style: Style = .menu, options: [(value: Value, name: String)]) {
        self.title = title; _selection = selection; self.style = style; self.options = options
    }

    private var chosen: Binding<Value> {
        Binding(get: { selection }, set: { if $0 != selection { UISound.play(.select); selection = $0 } })
    }

    var body: some View {
        if labels == .hidden { control } else { GlassRow { Text(title) } control: { control } }
    }

    private var control: some View {
        Group { if style == .menu { menu } else { segments } }
            .opacity(enabled ? 1 : 0.45)
            .modifier(AutomaticGamepadTarget(action: next))
    }

    /// A controller has no menu to point into: each press takes the next option.
    private func next() {
        guard !options.isEmpty else { return }
        let index = options.firstIndex { $0.value == selection } ?? -1
        chosen.wrappedValue = options[(index + 1) % options.count].value
    }

    private var menu: some View {
        GlassDropdown(title: title) {
            Text(verbatim: options.first { $0.value == selection }?.name ?? "")
        } content: { close in
            ForEach(options, id: \.value) { option in
                GlassDropdownRow(name: option.name, isOn: option.value == selection) { chosen.wrappedValue = option.value; close() }
            }
        }
    }

    private var segments: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.value) { option in
                let isChosen = option.value == selection
                Button { chosen.wrappedValue = option.value } label: {
                    Text(verbatim: option.name)
                        .font(.callout.weight(isChosen ? .semibold : .regular)).monospacedDigit().lineLimit(1)
                        .foregroundStyle(isChosen && active ? AnyShapeStyle(theme.palette?.onAccent ?? .white) : AnyShapeStyle(.primary))
                        .padding(.horizontal, 11).frame(minHeight: 22)
                        .background {
                            if isChosen {
                                Capsule().fill(.clear)
                                    .glassEffect(.regular.tint(theme.palette?.accent ?? .accentColor).interactive(), in: .capsule)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .glassEffect(.regular, in: .capsule)
        .animation(reduced ? nil : .smooth(duration: 0.22), value: selection)
        .accessibilityRepresentation {
            Picker(title, selection: chosen) { ForEach(options, id: \.value) { Text(verbatim: $0.name).tag($0.value) } }
        }
    }
}

/// A label and its control on one center line. `LabeledContent` aligns their text instead, which
/// leaves a tall control off center in a form row.
private struct GlassRow<Title: View, Control: View>: View {
    @ViewBuilder let title: Title
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            title
            Spacer(minLength: 0)
            control
        }
    }
}

/// The current choice as plain text that lights up under the pointer, and its list in a glass
/// popover with room to read and click.
struct GlassDropdown<Current: View, Rows: View>: View {
    @Environment(\.motionReduced) private var reduced
    let title: LocalizedStringKey
    @ViewBuilder let current: Current
    @ViewBuilder let content: (_ close: @escaping () -> Void) -> Rows
    @State private var isOpen = false
    @State private var height: CGFloat = 0
    @State private var hovered = false

    var body: some View {
        Button { UISound.play(.press); isOpen.toggle() } label: {
            HStack(spacing: 7) {
                current.lineLimit(1)
                Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 12).frame(minHeight: 28)
            // Glass washes out `.primary`.
            .background(Color(nsColor: .textColor).opacity(hovered || isOpen ? 0.13 : 0.08), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { hovered = $0 }
        .animation(reduced ? nil : .smooth(duration: 0.2), value: isOpen)
        .animation(reduced ? nil : .easeOut(duration: 0.12), value: hovered)
        .accessibilityLabel(title)
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            // A scroll view has no height of its own, so a popover would collapse around it.
            ScrollView {
                VStack(spacing: 2) { content { isOpen = false } }
                    .padding(8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: 240, height: min(max(height, 50), 420))
        }
    }
}

struct GlassDropdownRow: View {
    var icon: NSImage?
    let name: String
    let isOn: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(nsImage: icon).resizable().frame(width: 24, height: 24) }
                Text(verbatim: name).lineLimit(1)
                Spacer(minLength: 20)
                Image(systemName: "checkmark").font(.callout.weight(.semibold)).foregroundStyle(.tint).opacity(isOn ? 1 : 0)
            }
            .padding(.horizontal, 10).frame(minHeight: 34)
            .background(Color(nsColor: .textColor).opacity(hovered ? 0.09 : 0), in: .rect(cornerRadius: 9, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension View {
    /// For a menu whose label draws its own glass.
    func glassMenu() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

/// The app's switch, one size everywhere: the system's small one is flat and hard to hit.
struct MGSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View { MGSwitch(configuration: configuration) }
}

private struct MGSwitch: View {
    @Environment(\.labelsVisibility) private var labels
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appTheme) private var theme
    @Environment(\.motionReduced) private var reduced
    let configuration: ToggleStyleConfiguration

    private var isOn: Binding<Bool> {
        Binding(get: { configuration.isOn }, set: { UISound.play($0 ? .on : .off); configuration.isOn = $0 })
    }

    var body: some View {
        if labels == .hidden { control } else { GlassRow { configuration.label } control: { control } }
    }

    private var control: some View {
        Button { isOn.wrappedValue.toggle() } label: {
            Capsule().fill(configuration.isOn ? AnyShapeStyle((theme.palette?.accent ?? .accentColor).gradient) : AnyShapeStyle(Color(nsColor: .textColor).opacity(0.18)))
                .frame(width: 42, height: 24)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(.white).shadow(color: .black.opacity(0.2), radius: 1.5, y: 1).frame(width: 24, height: 19).padding(2.5)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.45)
        .animation(reduced ? nil : .smooth(duration: 0.2), value: configuration.isOn)
        .accessibilityRepresentation { Toggle(isOn: isOn) { configuration.label }.toggleStyle(.switch) }
        .modifier(AutomaticGamepadTarget { isOn.wrappedValue.toggle() })
    }
}

extension ToggleStyle where Self == MGSwitchStyle {
    static var mgSwitch: MGSwitchStyle { MGSwitchStyle() }
}

#Preview {
    @Previewable @State var on = true
    @Previewable @State var pick = 1
    VStack(alignment: .leading, spacing: 14) {
        GlassPicker("Controller", selection: $pick, options: [(1, "PlayStation"), (2, "Xbox")]).labelsHidden()
        GlassPicker("Frame limit", selection: $pick, style: .segmented, options: [(0, "Off"), (1, "30"), (2, "60"), (3, "120")]).labelsHidden()
        Toggle("Game Mode for games", isOn: $on)
        Toggle("Retina resolution", isOn: .constant(false))
        Toggle("Retina resolution", isOn: .constant(true)).disabled(true)
        Toggle("Animated backgrounds", isOn: $on).labelsHidden()
    }
    .toggleStyle(.mgSwitch)
    .frame(width: 320, alignment: .leading)
    .padding(24).glassEffect(.regular, in: .rect(cornerRadius: 24)).padding(20)
}
