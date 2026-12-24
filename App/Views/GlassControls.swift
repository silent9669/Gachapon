// SPDX-License-Identifier: GPL-3.0-only
// Gachapon — see LICENSE and NOTICE.
import SwiftUI

// macOS draws small pop-up buttons, segments and switches flat inside a glass card. These are the
// same controls on Liquid Glass, with a sound and a controller target like every button.

/// A choice from a list: a glass capsule that opens a menu, or a row of segments.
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
        if labels == .hidden { control } else { LabeledContent(title) { control } }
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
        Menu {
            Picker(title, selection: chosen) {
                ForEach(options, id: \.value) { Text(verbatim: $0.name).tag($0.value) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            GlassMenuLabel(text: options.first { $0.value == selection }?.name ?? "")
        }
        .glassMenu()
        .accessibilityLabel(title)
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

/// The capsule of a glass pop-up button.
struct GlassMenuLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: text).lineLimit(1)
            Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
        }
        .font(.callout)
        .padding(.horizontal, 11).frame(minHeight: 26)
        .glassEffect(.regular.interactive(), in: .capsule)
        .contentShape(.capsule)
    }
}

extension View {
    /// For a menu whose label draws its own glass.
    func glassMenu() -> some View {
        menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

/// A Liquid Glass switch: a tinted glass track with a thumb that slides.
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
        if labels == .hidden { control } else { LabeledContent { control } label: { configuration.label } }
    }

    private var control: some View {
        Button { isOn.wrappedValue.toggle() } label: {
            Color.clear.frame(width: 44, height: 24)
                .glassEffect(configuration.isOn ? .regular.tint(theme.palette?.accent ?? .accentColor).interactive() : .regular.interactive(), in: .capsule)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule().fill(.white).shadow(color: .black.opacity(0.28), radius: 2, y: 1).frame(width: 26, height: 18).padding(3)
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
