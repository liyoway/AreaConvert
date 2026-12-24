import Foundation
import Testing
@testable import Demo

private let japan = Locale(identifier: "ja_JP")

private func isClose(_ a: Double, _ b: Double, tolerance: Double = 1e-9) -> Bool {
    abs(a - b) <= tolerance * max(1, abs(b))
}

struct AreaTests {
    @Test func 坪から換算() {
        let area = Area(10, .tsubo)
        #expect(isClose(area.value(in: .squareMeter), 33.0578512, tolerance: 1e-6))
        #expect(isClose(area.value(in: .tatami), 20.4060810, tolerance: 1e-6))
    }

    @Test func 畳から換算() {
        let area = Area(6, .tatami)
        #expect(isClose(area.value(in: .squareMeter), 9.72))
        #expect(isClose(area.value(in: .tsubo), 2.9403))
    }

    @Test func 平方メートルから換算() {
        let area = Area(100, .squareMeter)
        #expect(isClose(area.value(in: .tsubo), 30.25))
        #expect(isClose(area.value(in: .tatami), 61.7283951, tolerance: 1e-6))
    }

    @Test(arguments: AreaUnit.allCases, AreaUnit.allCases)
    func 往復しても元の値に戻る(from: AreaUnit, to: AreaUnit) {
        let there = Area(12.34, from).value(in: to)
        #expect(isClose(Area(there, to).value(in: from), 12.34))
    }
}

struct AreaInputTests {
    @Test(arguments: [
        ("6", 6.0), ("4.5", 4.5), ("0", 0), ("0.", 0), (".", 0), (".5", 0.5),
        ("1,234.5", 1234.5), ("１２．５", 12.5), (" 8 ", 8),
    ])
    func 数字として読める(text: String, expected: Double) {
        #expect(AreaInput(text, locale: japan) == .value(expected))
    }

    @Test(arguments: ["", "  "])
    func 空欄(text: String) {
        #expect(AreaInput(text, locale: japan) == .empty)
    }

    @Test(arguments: ["abc", "-3", "1e5", "nan", "1.2.3", "6畳", "12,5", "1,2345", "1.5,000", ",5"])
    func 数字ではない(text: String) {
        #expect(AreaInput(text, locale: japan) == .notANumber)
    }

    @Test func 大きすぎる数字() {
        #expect(AreaInput("999999999", locale: japan) == .value(999_999_999))
        #expect(AreaInput("1000000000", locale: japan) == .tooLarge)
    }

    @Test func 小数点がカンマの地域() {
        let germany = Locale(identifier: "de_DE")
        #expect(AreaInput("4,5", locale: germany) == .value(4.5))
        #expect(AreaInput("1.234,5", locale: germany) == .value(1234.5))
        // 小数のつもりの点を桁区切りとして読むと10倍になるので、受け付けない
        #expect(AreaInput("4.5", locale: germany) == .notANumber)
    }
}

struct AreaFormatTests {
    @Test(arguments: [
        (9.72, "9.72"), (6.0, "6"), (2.9403, "2.94"), (1234.567, "1,234.57"),
        (0.0, "0"), (0.0049, "0.0049"),
    ])
    func 表示(value: Double, expected: String) {
        #expect(AreaFormat.string(value, locale: japan) == expected)
    }
}

struct TatamiRoomTests {
    @Test(arguments: [
        (0.05, 1), (1.0, 1), (4.5, 5), (5.2, 6), (6.0, 6), (6.1, 6), (200.0, 200),
        // 1坪と50坪。わずかな端数は描かない
        (2.0406, 2), (102.03, 102),
        // 計算の誤差で6をわずかに外れたとき
        (5.9999999, 6), (6.0000001, 6),
    ])
    func 描く枚数(mats: Double, expected: Int) {
        #expect(TatamiRoom.matCount(for: mats) == expected)
    }

    @Test func 広すぎるときは図を省略する() {
        #expect(TatamiRoom.canDraw(Area(98, .tsubo).value(in: .tatami)))
        #expect(!TatamiRoom.canDraw(Area(99, .tsubo).value(in: .tatami)))
    }

    @Test func ごく狭いときは何も出さない() {
        #expect(!TatamiRoom.isUseful(for: Area(0, .tsubo)))
        #expect(TatamiRoom.isUseful(for: Area(1, .squareMeter)))
        #expect(TatamiRoom.isUseful(for: Area(AreaInput.maximum, .tsubo)))
    }
}

struct TatamiGridTests {
    @Test func 八畳は欠けのない長方形に並べる() {
        for scale in [1.0, 2.0] {
            let grid = TatamiGrid(squares: 4, width: 440, scale: scale)
            #expect(grid.columns * grid.rows == 4)
        }
    }

    @Test(arguments: 1...100)
    func 枠からはみ出さない(squares: Int) {
        let grid = TatamiGrid(squares: squares, width: 320)
        #expect(grid.side > 0)
        #expect(grid.columns * grid.rows >= squares)
        #expect(CGFloat(grid.columns) * grid.side <= 320.001)
        #expect(grid.height <= TatamiGrid.maximumHeight + 0.001)
    }
}
