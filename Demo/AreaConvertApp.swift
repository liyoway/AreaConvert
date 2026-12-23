import SwiftUI

@main
struct AreaConvertApp: App {
    var body: some Scene {
        WindowGroup {
            // 単体テストでは画面を出さない。先に App Store や広告へ接続すると、購入のテスト環境に切り替わらない。
            if !Self.isRunningUnitTests {
                RootView()
            }
        }
    }

    private static var isRunningUnitTests: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        #else
        false
        #endif
    }
}

private struct RootView: View {
    @State private var adRemoval = AdRemoval()
    @State private var ads = Ads()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ConverterView()
            .environment(adRemoval)
            .environment(ads)
            .task { await adRemoval.observeTransactions() }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await adRemoval.refresh()
                await adRemoval.loadProduct()
            }
            // 購入済みの人には、同意の確認も広告の準備もしない
            .task(id: "\(adRemoval.status) \(scenePhase)") {
                guard scenePhase == .active, adRemoval.status == .notPurchased else { return }
                await ads.start(isNeeded: { adRemoval.status == .notPurchased })
            }
    }
}
