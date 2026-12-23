import Foundation

enum AreaFormat {
    /// 小数第2位まで。それでは 0 になってしまう小さな値は有効数字2桁で表示する。
    static func string(_ value: Double, locale: Locale = .current) -> String {
        let style = FloatingPointFormatStyle<Double>.number
            .locale(locale)
            .rounded(rule: .toNearestOrAwayFromZero)
        if value > 0, value < 0.01 {
            return value.formatted(style.precision(.significantDigits(1...2)))
        }
        return value.formatted(style.precision(.fractionLength(0...2)))
    }
}
