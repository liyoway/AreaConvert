import GoogleMobileAds
import Observation
import OSLog
import SwiftUI
import UserMessagingPlatform

private let logger = Logger(subsystem: "liyoway.Demo", category: "Ads")

/// 広告を出す前の準備（同意の確認と SDK の起動）。
/// トラッキングの許可（ATT）は求めず、パーソナライズしない広告だけを出す。
@MainActor
@Observable
final class Ads {
    private(set) var isReady = false
    /// 欧州などで、あとから同意を変更できる入口を出す必要があるか。
    private(set) var needsPrivacyOptions = false
    private var isStarting = false

    func start() async {
        guard !isReady, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }

        let consent = ConsentInformation.shared
        do {
            try await consent.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            // 確認できなくても、前回までの同意が有効なら canRequestAds は true になる
            logger.error("Consent: \(error.localizedDescription, privacy: .public)")
        }
        needsPrivacyOptions = consent.privacyOptionsRequirementStatus == .required
        guard consent.canRequestAds else { return }

        let configuration = MobileAds.shared.requestConfiguration
        configuration.publisherPrivacyPersonalizationState = .disabled
        configuration.setPublisherFirstPartyIDEnabled(false)
        await MobileAds.shared.start()
        isReady = true
    }

    func presentPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
    }
}

/// 画面の下に置くバナー。広告が届くまでと、入力中は場所を取らない。
struct AdBannerSlot: View {
    let isHidden: Bool

    @State private var width: CGFloat = 0
    @State private var isLoaded = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isVisible: Bool { isLoaded && !isHidden }

    /// 結果の邪魔にならないよう、低い標準サイズから幅に収まるものを選ぶ。
    private var adSize: AdSize {
        // 横向きの iPhone は幅が広くても縦が狭い
        if verticalSizeClass == .compact { return AdSizeBanner }
        return switch width {
        case 728...: AdSizeLeaderboard
        case 468...: AdSizeFullBanner
        default: AdSizeBanner
        }
    }

    var body: some View {
        ZStack {
            if width > 0 {
                AdBanner(adSize: adSize, isLoaded: $isLoaded)
                    .frame(width: adSize.size.width, height: adSize.size.height)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: isVisible ? adSize.size.height : 0, alignment: .top)
        .clipped()
        .opacity(isVisible ? 1 : 0)
        .background(isVisible ? Color.washi : .clear, ignoresSafeAreaEdges: .bottom)
        .overlay(alignment: .top) {
            if isVisible { Divider() }
        }
        .accessibilityHidden(!isVisible)
        // 大きさが変わったら、新しい広告が届くまで空白を見せない
        .onChange(of: adSize.size) { isLoaded = false }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

private struct AdBanner: UIViewRepresentable {
    let adSize: AdSize
    @Binding var isLoaded: Bool

    func makeUIView(context: Context) -> BannerHostView {
        let isLoaded = $isLoaded
        return BannerHostView(adSize: adSize) { isLoaded.wrappedValue = true }
    }

    func updateUIView(_ host: BannerHostView, context: Context) {
        host.resize(to: adSize)
    }
}

/// 画面に載ってから広告を読み込む。載る前に読み込むと、SDK が「画面に収まらない」と判断することがある。
private final class BannerHostView: UIView, BannerViewDelegate {
    private let banner: BannerView
    private let onLoad: () -> Void
    private var hasAd = false
    private var isLoading = false

    init(adSize: AdSize, onLoad: @escaping () -> Void) {
        banner = BannerView(adSize: adSize)
        self.onLoad = onLoad
        super.init(frame: CGRect(origin: .zero, size: adSize.size))

        banner.adUnitID = Bundle.main.object(forInfoDictionaryKey: "AdMobBannerUnitID") as? String
        banner.delegate = self
        addSubview(banner)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(loadIfNeeded),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // この時点ではまだ配置の途中なので、次の周回で読み込む
        DispatchQueue.main.async { [weak self] in self?.loadIfNeeded() }
    }

    func resize(to adSize: AdSize) {
        guard banner.adSize.size != adSize.size else { return }
        banner.adSize = adSize
        hasAd = false
        isLoading = false
        loadIfNeeded()
    }

    /// 圏外などで届いていなければ、アプリに戻ったときにも取り直す。
    @objc private func loadIfNeeded() {
        guard window != nil, !hasAd, !isLoading else { return }
        isLoading = true
        banner.load(Request())
    }

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        logger.info("Banner loaded")
        hasAd = true
        isLoading = false
        onLoad()
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        isLoading = false
        logger.error("Banner: \(error.localizedDescription, privacy: .public)")
    }
}
