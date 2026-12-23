import StoreKit
import SwiftUI

/// 広告の非表示、購入の復元、プライバシーの入口。
struct AdRemovalCard: View {
    @Environment(AdRemoval.self) private var adRemoval
    @Environment(Ads.self) private var ads
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let privacyPolicy = URL(string: "https://github.com/liyoway/AreaConvert/blob/main/PRIVACY.md")!

    var body: some View {
        @Bindable var adRemoval = adRemoval

        VStack(spacing: 0) {
            switch adRemoval.status {
            case .checking:
                EmptyView()
            case .purchased:
                Label("広告を非表示にしています", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .rowPadding()
                Divider()
            case .notPurchased:
                purchaseButton
                Divider()
                Button("購入を復元") {
                    Task { await adRemoval.restore() }
                }
                .rowPadding()
                Divider()
            }

            if ads.needsPrivacyOptions {
                Button("広告の同意設定") {
                    Task { await ads.presentPrivacyOptions() }
                }
                .rowPadding()
                Divider()
            }
            Link("プライバシーポリシー", destination: Self.privacyPolicy)
                .rowPadding()
        }
        .font(.subheadline)
        .disabled(adRemoval.isWorking)
        .card(verticalPadding: 2)
        .alert(
            "広告の非表示",
            isPresented: Binding(get: { adRemoval.notice != nil }, set: { if !$0 { adRemoval.notice = nil } }),
            presenting: adRemoval.notice
        ) { _ in
            Button("OK") {}
        } message: { notice in
            Text(notice.message)
        }
    }

    private var purchaseButton: some View {
        // 大きい文字では、説明と価格を横に並べると読めなくなる
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))

        return Button {
            Task { await adRemoval.purchase() }
        } label: {
            layout {
                VStack(alignment: .leading, spacing: 2) {
                    Text("広告を非表示にする")
                        .fontWeight(.semibold)
                    Text("一度の購入でずっと有効です")
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if adRemoval.isWorking {
                    ProgressView()
                } else if let product = adRemoval.product {
                    Text(product.displayPrice)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
            }
            .contentShape(.rect)
        }
        .rowPadding()
    }
}

private extension View {
    func rowPadding() -> some View {
        multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.vertical, 4)
    }
}
