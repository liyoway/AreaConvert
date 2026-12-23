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

        let (decimal, grouping): (Character, Character) = locale.decimalSeparator == "," ? (",", ".") : (".", ",")
        guard let ungrouped = Self.removingGrouping(grouping, from: normalized, decimal: decimal) else {
            self = .notANumber
            return
        }
        normalized = ungrouped.replacingOccurrences(of: String(decimal), with: ".")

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

    /// 桁区切りを取り除く。「12,5」のように3桁ごとでなければ、小数のつもりかもしれないので nil を返す。
    private static func removingGrouping(_ grouping: Character, from text: String, decimal: Character) -> String? {
        guard text.contains(grouping) else { return text }
        let parts = text.split(separator: decimal, maxSplits: 1, omittingEmptySubsequences: false)
        let groups = parts[0].split(separator: grouping, omittingEmptySubsequences: false)
        guard !parts.dropFirst().contains(where: { $0.contains(grouping) }),
              (1...3).contains(groups[0].count),
              groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
        return text.filter { $0 != grouping }
    }
}
