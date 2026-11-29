#if DEBUG
import SwiftUI
import UIKit

private enum BetPreviewState: String, CaseIterable, Identifiable {
    case resting = "Resting"
    case pressed = "Pressed"
    case wager = "Wager placed"
    case disabled = "Disabled"
    case drop = "Drag over"

    var id: Self { self }

    var tokens: (fill: HardwayLightTheme.Token, border: HardwayLightTheme.Token, text: HardwayLightTheme.Token) {
        switch self {
        case .resting: (.tileFill, .tileBorder, .tileText)
        case .pressed: (.pressedFill, .pressedBorder, .pressedText)
        case .wager: (.wagerFill, .wagerBorder, .wagerText)
        case .disabled: (.disabledFill, .disabledBorder, .disabledText)
        case .drop: (.dropFill, .dropBorder, .dropText)
        }
    }
}

struct CrapsThemeEditor: View {
    private static let draftKey = "CrapsLightThemeDraft"
    @State private var theme: HardwayLightTheme
    @State private var state = BetPreviewState.resting
    @State private var showWager = false
    @GestureState private var chipOffset = CGSize.zero
    @State private var token = HardwayLightTheme.Token.canvas
    @State private var hex = ""
    @State private var invalidHex = false
    @State private var copied = false
    @FocusState private var editingHex: Bool

    init() {
        var theme = HardwayLightTheme.current
        if !UserDefaults.standard.bool(forKey: "LightThemeChipPaletteOverride") {
            let palette = ChipColorSet.current.lightVariant
            for (token, color) in [
                (HardwayLightTheme.Token.chipFace, palette.backgroundColor),
                (.chipRing1, palette.ring1Color),
                (.chipRing2, palette.ring2Color),
                (.chipText, palette.textColor),
            ] {
                theme.colors[token] = Self.packed(color)
            }
        }
        _theme = State(initialValue: theme)
    }

    private var rgba: UInt32 { theme.colors[token] ?? 0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                preview

                Picker("Preview state", selection: $state) {
                    ForEach(BetPreviewState.allCases) { Text($0.rawValue).tag($0) }
                }

                if state != .wager {
                    Toggle("Show a $15 wager", isOn: $showWager)
                }

                Divider()

                Picker("Color", selection: $token) {
                    ForEach(HardwayLightTheme.Token.allCases, id: \.self) {
                        Text($0.label).tag($0)
                    }
                }
                Menu("Load light chip palette") {
                    ForEach(ChipColorSet.all, id: \.name) { palette in
                        Button(palette.name) { loadPalette(palette.lightVariant) }
                    }
                }
                ColorPicker("Swatch", selection: swatch, supportsOpacity: false)
                HStack {
                    Text("Hex RGBA")
                    Spacer()
                    TextField("#RRGGBBAA", text: $hex)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .multilineTextAlignment(.trailing)
                        .focused($editingHex)
                        .submitLabel(.done)
                        .onSubmit(commitHex)
                    Button("Apply", action: commitHex)
                }
                if invalidHex {
                    Text("Enter 6 hex digits for RGB or 8 for RGBA.")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
                VStack(alignment: .leading) {
                    Text("Opacity \(Int((Double(rgba & 255) / 255 * 100).rounded()))%")
                    Slider(value: opacity, in: 0...255, step: 1)
                        .accessibilityLabel("Opacity")
                }
                Divider()
                ViewThatFits {
                    HStack(spacing: 20) { exportButtons }
                    VStack(alignment: .leading, spacing: 12) { exportButtons }
                }
            }
            .padding()
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Light Theme Editor")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            syncHex()
            HardwayLightTheme.current = theme
            NotificationCenter.default.post(name: .gameThemeDidChange, object: nil)
        }
        .onChange(of: token) { _, token in
            syncHex()
            if let matchingState = BetPreviewState.allCases.first(where: {
                let tokens = $0.tokens
                return token == tokens.fill || token == tokens.border || token == tokens.text
            }) {
                state = matchingState
            }
            if token == .wagerChipFace || token == .wagerChipLockedFace || token == .wagerChipText || token == .wagerChipStroke {
                showWager = true
                if token == .wagerChipLockedFace { state = .disabled }
            }
        }
        .onChange(of: theme.colors) { previous, colors in
            let chipTokens: [HardwayLightTheme.Token] = [.chipFace, .chipRing1, .chipRing2, .chipText]
            if chipTokens.contains(where: { previous[$0] != colors[$0] }) {
                UserDefaults.standard.set(true, forKey: "LightThemeChipPaletteOverride")
            }
            UserDefaults.standard.set(
                Dictionary(uniqueKeysWithValues: colors.map {
                    ($0.key.rawValue, String(format: "%08X", $0.value))
                }),
                forKey: Self.draftKey
            )
            HardwayLightTheme.current = theme
            NotificationCenter.default.post(name: .gameThemeDidChange, object: nil)
            copied = false
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Craps")
                .font(.headline)
                .foregroundStyle(Color(uiColor: theme.color(.text)))
            Text("Point is 10! Roll the point again to win.")
                .font(.subheadline)
                .foregroundStyle(Color(uiColor: theme.color(.secondaryText)))
            HStack(spacing: 12) {
                Image(uiImage: FlipDiceScene.faceImage(
                    number: 5,
                    face: UIColor(white: 0.98, alpha: 1),
                    pips: theme.color(.dicePips)
                ))
                .resizable()
                .frame(width: 32, height: 32)
                Text("Bets are ON")
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: theme.color(.betsOnFill)), in: RoundedRectangle(cornerRadius: 12))
            }
            PassLinePreview(theme: theme, state: state, showWager: showWager)
                .frame(height: 76)
            HStack(spacing: -8) {
                ForEach([1, 5, 25, 50, 100], id: \.self) { value in
                    VStack(spacing: 4) {
                        ChipPreview(value: value, colors: theme.chips)
                            .frame(width: 44, height: 44)
                        Circle()
                            .fill(value == 5 ? Color(uiColor: theme.color(.chipSelection)) : .clear)
                            .frame(width: 5, height: 5)
                    }
                }
            }
            .accessibilityHidden(true)
            Text("Drag the wager chip to preview")
                .font(.caption)
                .foregroundStyle(Color(uiColor: theme.color(.secondaryText)))
            WagerChipPreview(appearance: theme.wagerChip)
                .frame(width: 36, height: 36)
                .offset(
                    x: min(max(chipOffset.width, 0), 180),
                    y: min(max(chipOffset.height, -12), 12)
                )
                .gesture(DragGesture().updating($chipOffset) { value, offset, _ in
                    offset = value.translation
                })
                .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: theme.color(.canvas)), in: RoundedRectangle(cornerRadius: 16))
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder
    private var exportButtons: some View {
        Button(copied ? "Copied Swift" : "Copy Swift") {
            UIPasteboard.general.string = swiftPreset
            copied = true
        }
        Button("Print to Console") { print(swiftPreset) }
        Button("Reset Light", role: .destructive) {
            theme = .light
            syncHex()
        }
    }

    private var swiftPreset: String {
        let lines = HardwayLightTheme.Token.allCases.map {
            let hex = String(format: "%08X", theme.colors[$0] ?? 0)
            return "    .\($0.rawValue): 0x\(hex),"
        }
        return (["static let light = HardwayLightTheme(colors: ["] + lines + ["])"]).joined(separator: "\n")
    }

    private var swatch: Binding<Color> {
        Binding {
            Color(uiColor: theme.color(token).withAlphaComponent(1))
        } set: { color in
            let resolved = color.resolve(in: EnvironmentValues())
            let rgb = [resolved.red, resolved.green, resolved.blue].reduce(UInt32(0)) {
                ($0 << 8) | UInt32((min(max($1, 0), 1) * 255).rounded())
            }
            setColor((rgb << 8) | (rgba & 255))
        }
    }

    private var opacity: Binding<Double> {
        Binding { Double(rgba & 255) } set: { setColor((rgba & 0xFFFFFF00) | UInt32($0)) }
    }

    private func loadPalette(_ palette: ChipColorSet) {
        for (token, color) in [
            (HardwayLightTheme.Token.chipFace, palette.backgroundColor),
            (.chipRing1, palette.ring1Color),
            (.chipRing2, palette.ring2Color),
            (.chipText, palette.textColor),
        ] {
            theme.colors[token] = Self.packed(color)
        }
        syncHex()
    }

    private static func packed(_ color: UIColor) -> UInt32 {
        let resolved = Color(uiColor: color).resolve(in: EnvironmentValues())
        return [resolved.red, resolved.green, resolved.blue, resolved.opacity].reduce(UInt32(0)) {
            ($0 << 8) | UInt32((min(max($1, 0), 1) * 255).rounded())
        }
    }

    private func setColor(_ value: UInt32) {
        theme.colors[token] = value
        syncHex()
    }

    private func syncHex() {
        hex = String(format: "#%08X", rgba)
        invalidHex = false
    }

    private func commitHex() {
        let input = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = input.hasPrefix("#") ? String(input.dropFirst()) : input
        guard (digits.count == 6 || digits.count == 8), let value = UInt32(digits, radix: 16) else {
            invalidHex = true
            return
        }
        setColor(digits.count == 6 ? (value << 8) | (rgba & 255) : value)
        editingHex = false
    }
}

private struct PassLinePreview: UIViewRepresentable {
    let theme: HardwayLightTheme
    let state: BetPreviewState
    let showWager: Bool

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        let control = PassLineControl(title: "Pass Line")
        BetDragManager.shared.unregisterDropTarget(control)
        control.isUserInteractionEnabled = false
        container.addSubview(control)
        NSLayoutConstraint.activate([
            control.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            control.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            control.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        guard let control = container.subviews.first as? PassLineControl else { return }
        let tokens = state.tokens
        let amount = state == .wager || showWager ? 15 : 0
        if control.betAmount != amount {
            control.betAmount = amount
        }
        control.transform = state == .pressed ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity
        control.applyThemePreview(
            fill: theme.color(tokens.fill),
            border: theme.color(tokens.border),
            text: theme.color(tokens.text)
        )
        (control.betView as? SmallBetChip)?.appearance = theme.wagerChip
        (control.betView as? SmallBetChip)?.setLocked(state == .disabled)
    }
}

private struct ChipPreview: UIViewRepresentable {
    let value: Int
    let colors: ChipColorSet

    func makeUIView(context: Context) -> ProgrammaticChipView {
        let chip = ProgrammaticChipView(value: value, size: 44, colorSet: colors)
        chip.isUserInteractionEnabled = false
        return chip
    }

    func updateUIView(_ chip: ProgrammaticChipView, context: Context) {
        colors.apply(to: chip)
    }
}

private struct WagerChipPreview: UIViewRepresentable {
    let appearance: SmallBetChip.Appearance

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        let chip = SmallBetChip()
        chip.amount = 15
        chip.isUserInteractionEnabled = false
        container.addSubview(chip)
        NSLayoutConstraint.activate([
            chip.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            chip.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    func updateUIView(_ container: UIView, context: Context) {
        (container.subviews.first as? SmallBetChip)?.appearance = appearance
    }
}
#endif
