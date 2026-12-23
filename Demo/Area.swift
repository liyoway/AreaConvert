import Foundation

/// 広さの単位。換算係数はここだけで定義する。
enum AreaUnit: String, CaseIterable, Identifiable {
    case tsubo
    case tatami
    case squareMeter

    var id: Self { self }

    /// 1単位あたりの平方メートル。
    var squareMeters: Double {
        switch self {
        case .tsubo: 400.0 / 121.0  // 1坪 = 6尺四方 = (20/11 m)²
        case .tatami: 1.62          // 不動産広告の表示基準（1畳 = 1.62m²以上）
        case .squareMeter: 1
        }
    }

    var symbol: String {
        switch self {
        case .tsubo: "坪"
        case .tatami: "畳"
        case .squareMeter: "m²"
        }
    }

    /// 読み上げ用の名前。
    var spokenName: String {
        switch self {
        case .tsubo: "坪"
        case .tatami: "畳"
        case .squareMeter: "平方メートル"
        }
    }
}

/// 広さ。内部では平方メートルで持ち、どの単位でも取り出せる。
struct Area: Equatable {
    let squareMeters: Double

    init(_ value: Double, _ unit: AreaUnit) {
        squareMeters = value * unit.squareMeters
    }

    func value(in unit: AreaUnit) -> Double {
        squareMeters / unit.squareMeters
    }
}
