import Foundation

/// 入力欄の文字列を数値として読み取った結果。
enum AreaInput: Equatable {
    case empty
    case value(Double)
    case notANumber
    case tooLarge

    static let maximum = 999_999_999.0

    init(_ text: String, locale: Locale = .current) {
        // 全角の数字や記号も受け付ける
        var normalized = (text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalized.isEmpty else {
            self = .empty
            return
        }

        if locale.decimalSeparator == "," {
            normalized = normalized
                .replacingOccurrences(of: ".", with: "")
                .replacingOccurrences(of: ",", with: ".")
        } else {
            normalized = normalized.replacingOccurrences(of: ",", with: "")
        }

        // Double() は "1e5" や "nan" も通すので、先に文字を確認する
        guard normalized.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else {
            self = .notANumber
            return
        }
        // "." だけのときは小数を打ち始めたところ
        guard let value = Double(normalized == "." ? "0" : normalized) else {
            self = .notANumber
            return
        }
        self = value <= Self.maximum ? .value(value) : .tooLarge
    }
}
