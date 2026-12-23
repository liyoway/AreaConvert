import Observation
import StoreKit

/// 「広告を非表示」の購入状態。App Store が記録している購入だけを信用し、端末には保存しない。
@MainActor
@Observable
final class AdRemoval {
    nonisolated static let productID = "liyoway.Demo.removeads"

    enum Status {
        case checking
        case notPurchased
        case purchased
    }

    enum Notice: Equatable {
        case pending
        case restored
        case nothingToRestore
        case unavailable
        case failed

        var message: String {
            switch self {
            case .pending: "購入は承認待ちです。承認されると広告が消えます。"
            case .restored: "購入を復元しました。"
            case .nothingToRestore: "復元できる購入が見つかりませんでした。購入したときと同じ Apple アカウントか確認してください。"
            case .unavailable: "App Store に接続できませんでした。時間をおいてもう一度お試しください。"
            case .failed: "購入を完了できませんでした。もう一度お試しください。"
            }
        }
    }

    private(set) var status: Status = .checking
    private(set) var product: Product?
    private(set) var isWorking = false
    var notice: Notice?

    /// 購入や復元のたびに増やす。それより前に始めた確認の結果は古いので使わない。
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private let checkEntitlement: () async -> Bool

    /// テストでは、App Store への確認を差し替えられるようにしている。
    init(checkEntitlement: @escaping () async -> Bool = AdRemoval.isEntitled) {
        self.checkEntitlement = checkEntitlement
    }

    /// アプリの起動中ずっと呼んでおく。別の端末での購入、承認、返金もここに届く。
    func observeTransactions() async {
        for await update in Transaction.updates {
            guard case .verified(let transaction) = update else { continue }
            await transaction.finish()
            await refresh()
        }
    }

    func refresh() async {
        let started = generation
        let isPurchased = await checkEntitlement()
        // 途中で止められた確認は最後まで読めていないので、未購入と決めつけない
        guard !Task.isCancelled, started == generation else { return }
        status = isPurchased ? .purchased : .notPurchased
    }

    nonisolated static func isEntitled() async -> Bool {
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               transaction.productID == productID,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Self.productID]).first
    }

    func purchase() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        await loadProduct()
        guard let product else {
            notice = .unavailable
            return
        }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                generation += 1
                status = .purchased
                await transaction.finish()
            case .success(.unverified):
                notice = .failed
            case .pending:
                notice = .pending
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch StoreKitError.userCancelled {
            // 本人が閉じただけなので何も出さない
        } catch {
            notice = .failed
        }
    }

    func restore() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return
        } catch {
            notice = .unavailable
            return
        }
        generation += 1
        await refresh()
        notice = status == .purchased ? .restored : .nothingToRestore
    }
}
