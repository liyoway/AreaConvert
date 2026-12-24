import SwiftUI

struct ConverterView: View {
    @AppStorage("inputUnit") private var unit: AreaUnit = .tatami
    @State private var text = ""
    @FocusState private var isInputFocused: Bool
    @Environment(AdRemoval.self) private var adRemoval
    @Environment(Ads.self) private var ads
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var input: AreaInput { AreaInput(text) }

    private var area: Area? {
        guard case .value(let value) = input else { return nil }
        return Area(value, unit)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let hasWidth = proxy.size.width >= 640
                let isWide = hasWidth && !typeSize.isAccessibilitySize
                // iPad は縦にも余裕があるので、数字と図を大きくする
                let isRoomy = hasWidth && verticalSizeClass == .regular
                let columns = isWide
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                    : AnyLayout(VStackLayout(spacing: 16))

                ScrollView {
                    columns {
                        VStack(spacing: 16) {
                            InputCard(text: $text, unit: $unit, input: input, isRoomy: isRoomy, isFocused: $isInputFocused)
                            if isWide {
                                AdRemovalCard()
                            }
                        }
                        VStack(spacing: 16) {
                            ResultCard(area: area, inputUnit: unit, isRoomy: isRoomy)
                            if let area, TatamiRoom.isUseful(for: area) {
                                TatamiRoom(area: area, isRoomy: isRoomy)
                            }
                            Text("1坪 = 3.3058m²、1畳 = 1.62m²（不動産広告の基準）で計算しています。畳の大きさは地域や建物によって異なります。")
                                .font(.footnote)
                                .foregroundStyle(Color.subtle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 4)
                            if !isWide {
                                AdRemovalCard()
                            }
                        }
                    }
                    .frame(maxWidth: isRoomy ? (isWide ? 1080 : 760) : (isWide ? 920 : 560))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if ads.isReady, adRemoval.status == .notPurchased {
                    AdBannerSlot(isHidden: isInputFocused)
                }
            }
            .background(Color.washi.ignoresSafeArea())
            .navigationTitle("面積変換")
            .navigationBarTitleDisplayMode(.inline)
            // iPhone の横向きは縦が狭いので、キーボードを出しても結果が見えるようにする
            .toolbar(verticalSizeClass == .compact ? .hidden : .automatic, for: .navigationBar)
            // キーボードの上に置くと小さい画面で結果に重なるので、ナビゲーションバーに出す。
            // バーを隠す横向きだけはキーボードの上に置く。
            .toolbar {
                if verticalSizeClass == .compact {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("完了") { isInputFocused = false }
                    }
                } else if isInputFocused {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完了") { isInputFocused = false }
                    }
                }
            }
        }
    }
}

private struct InputCard: View {
    @Binding var text: String
    @Binding var unit: AreaUnit
    let input: AreaInput
    let isRoomy: Bool
    var isFocused: FocusState<Bool>.Binding

    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 52.0

    private var errorMessage: String? {
        switch input {
        case .empty, .value: nil
        case .notANumber: "数字を入力してください"
        case .tooLarge: "数字が大きすぎます"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .submitLabel(.done)
                    .focused(isFocused)
                    .font(.system(size: isRoomy ? numberSize * 1.4 : numberSize, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .accessibilityLabel("広さ")
                    .accessibilityValue(text.isEmpty ? "未入力" : "\(text)\(unit.spokenName)")

                if !text.isEmpty {
                    Button {
                        text = ""
                        isFocused.wrappedValue = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.tertiary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("入力を消す")
                }

                Text(unit.symbol)
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }

            Picker("単位", selection: $unit) {
                ForEach(AreaUnit.allCases) { unit in
                    Text(unit.symbol)
                        .accessibilityLabel(unit.spokenName)
                        .tag(unit)
                }
            }
            .pickerStyle(.segmented)

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }
        }
        .card()
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
    }
}

private struct ResultCard: View {
    let area: Area?
    let inputUnit: AreaUnit
    let isRoomy: Bool
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        VStack(spacing: 0) {
            ForEach(AreaUnit.allCases) { unit in
                if unit != AreaUnit.allCases.first {
                    Divider()
                }
                row(for: unit)
            }
        }
        .card(verticalPadding: 4)
    }

    private func row(for unit: AreaUnit) -> some View {
        let value = area.map { AreaFormat.string($0.value(in: unit)) }

        return HStack(alignment: .firstTextBaseline) {
            Text(unit.symbol)
                .font(isRoomy ? .title2.weight(.semibold) : .headline)
                .foregroundStyle(Color.subtle)
            Spacer(minLength: 12)
            Text(value ?? "—")
                .font(.system(isRoomy ? .largeTitle : .title, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                // 入力した単位は控えめにして、換算結果を目立たせる
                .foregroundStyle(value == nil || unit == inputUnit ? Color.subtle : .primary)
                .textSelection(.enabled)
        }
        .padding(.vertical, isRoomy ? 20 : verticalSizeClass == .compact ? 8 : 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unit.spokenName)
        .accessibilityValue(value ?? "未入力")
    }
}

extension View {
    func card(verticalPadding: CGFloat = 16) -> some View {
        self
            .padding(.horizontal, 18)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: .rect(cornerRadius: 20, style: .continuous))
    }
}

#Preview {
    ConverterView()
        .environment(AdRemoval())
        .environment(Ads())
}
