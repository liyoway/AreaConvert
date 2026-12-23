import StoreKit
import StoreKitTest
import Testing
@testable import Demo

/// AreaConvert.storekit を使った、実際の課金が発生しない購入テスト。
@MainActor
@Suite(.serialized)
final class AdRemovalTests {
    private let session: SKTestSession
    private let adRemoval = AdRemoval()

    init() throws {
        session = try SKTestSession(configurationFileNamed: "AreaConvert")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }

    // 残しておくと、同じシミュレータで開いたアプリが「購入済み」のままになる
    deinit {
        session.clearTransactions()
    }

    @Test func 商品を読み込める() async {
        await adRemoval.loadProduct()
        #expect(adRemoval.product?.id == AdRemoval.productID)
        #expect(adRemoval.product?.type == .nonConsumable)
    }

    @Test func 購入すると広告が消え_次回も覚えている() async {
        await adRemoval.refresh()
        #expect(adRemoval.status == .notPurchased)

        await adRemoval.purchase()
        #expect(adRemoval.status == .purchased)
        #expect(adRemoval.notice == nil)

        let nextLaunch = AdRemoval()
        await nextLaunch.refresh()
        #expect(nextLaunch.status == .purchased)
    }

    @Test func 返金されると広告が戻る() async throws {
        await adRemoval.purchase()
        #expect(adRemoval.status == .purchased)

        let transaction = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        // 返金の反映は少し遅れる。テスト環境は取引番号を使い回すので、
        // Transaction.updates ではなく、アプリに戻ったときと同じ refresh() で確かめる。
        for _ in 0..<50 where adRemoval.status == .purchased {
            try await Task.sleep(for: .milliseconds(100))
            await adRemoval.refresh()
        }
        #expect(adRemoval.status == .notPurchased)
    }

    @Test func 購入の復元() async throws {
        await adRemoval.restore()
        #expect(adRemoval.notice == .nothingToRestore)

        try await session.buyProduct(identifier: AdRemoval.productID)
        await adRemoval.restore()
        #expect(adRemoval.status == .purchased)
        #expect(adRemoval.notice == .restored)
    }

    @Test func 承認待ちでは広告を消さない() async {
        session.askToBuyEnabled = true
        await adRemoval.purchase()
        #expect(adRemoval.notice == .pending)
        #expect(adRemoval.status != .purchased)
    }

    @Test func 購入に失敗したら知らせる() async throws {
        await adRemoval.loadProduct()
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        await adRemoval.purchase()
        #expect(adRemoval.notice == .failed)
        #expect(adRemoval.status != .purchased)
    }

    @Test func 購入より前に始めた確認で_購入が取り消されない() async {
        let gate = AsyncStream<Void>.makeStream()
        let adRemoval = AdRemoval(checkEntitlement: {
            for await _ in gate.stream { break }
            return false
        })
        let staleCheck = Task { await adRemoval.refresh() }
        await Task.yield()

        await adRemoval.purchase()
        #expect(adRemoval.status == .purchased)

        gate.continuation.yield()
        await staleCheck.value
        #expect(adRemoval.status == .purchased)
    }

    @Test func 途中で止められた確認で_未購入にしない() async {
        await adRemoval.purchase()
        #expect(adRemoval.status == .purchased)

        let check = Task { await adRemoval.refresh() }
        check.cancel()
        await check.value
        #expect(adRemoval.status == .purchased)
    }
}
