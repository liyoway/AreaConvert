import SwiftUI

/// 広さを畳の枚数で見せる図。正方形1つが畳2枚で、端数は最後の1枚の長さで表す。
struct TatamiRoom: View {
    let area: Area
    var isRoomy = false

    private static let maximumMats = 200.0

    private var mats: Double { area.value(in: .tatami) }
    private var matCount: Int { Self.matCount(for: mats) }
    private var squareCount: Int { (matCount + 1) / 2 }
    private var scale: CGFloat { isRoomy ? 2 : 1 }

    /// これより狭いと、図も枚数も意味がない。
    static func isUseful(for area: Area) -> Bool {
        area.value(in: .tatami) >= 0.05
    }

    /// 広すぎると1枚が小さくなり、広さを想像する役に立たない。
    static func canDraw(_ mats: Double) -> Bool {
        mats <= maximumMats
    }

    /// 描く枚数。わずかな端数は細い線にしか見えないので描かない。
    static func matCount(for mats: Double) -> Int {
        let whole = Int(mats.rounded(.down))
        let remainder = mats - Double(whole)
        return whole == 0 || remainder >= 0.15 ? whole + 1 : whole
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("畳 \(AreaFormat.string(mats))枚分の広さ")
                .font(.subheadline)
                .foregroundStyle(Color.subtle)

            if Self.canDraw(mats) {
                FittedToGrid(squares: squareCount, scale: scale) {
                    Canvas { context, size in
                        draw(in: context, size: size)
                    }
                }
                .accessibilityHidden(true)
            } else {
                Text("\(Int(Self.maximumMats))畳を超える広さは、図を省略しています。")
                    .font(.footnote)
                    .foregroundStyle(Color.subtle)
            }
        }
        .card()
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let grid = TatamiGrid(squares: squareCount, width: size.width, scale: scale)
        let half = grid.side / 2
        let gap = min(1.5, grid.side * 0.04)

        for index in 0..<matCount {
            let square = index / 2
            let column = square % grid.columns
            let row = square / grid.columns
            let isHorizontal = (column + row).isMultiple(of: 2)
            let offset = index.isMultiple(of: 2) ? 0 : half
            let origin = CGPoint(x: CGFloat(column) * grid.side, y: CGFloat(row) * grid.side)

            let fraction = min(1, mats - Double(index))
            let length = grid.side * fraction
            let frame = isHorizontal
                ? CGRect(x: origin.x, y: origin.y + offset, width: length, height: half)
                : CGRect(x: origin.x + offset, y: origin.y, width: half, height: length)

            let mat = frame.insetBy(dx: min(gap / 2, frame.width / 4), dy: min(gap / 2, frame.height / 4))
            context.fill(Path(mat), with: .color(.igusa))

            // 畳縁は長い辺の両側に付く
            let edge = half * 0.12
            let edges = isHorizontal
                ? [CGRect(x: mat.minX, y: mat.minY, width: mat.width, height: edge),
                   CGRect(x: mat.minX, y: mat.maxY - edge, width: mat.width, height: edge)]
                : [CGRect(x: mat.minX, y: mat.minY, width: edge, height: mat.height),
                   CGRect(x: mat.maxX - edge, y: mat.minY, width: edge, height: mat.height)]
            for rect in edges {
                context.fill(Path(rect), with: .color(.heri))
            }
        }
    }
}

/// 決まった枠の中に、同じ大きさの正方形をできるだけ大きく並べる。
struct TatamiGrid: Equatable {
    let columns: Int
    let rows: Int
    let side: CGFloat

    static let maximumSide: CGFloat = 66
    static let maximumHeight: CGFloat = 132

    var height: CGFloat { CGFloat(rows) * side }

    init(squares: Int, width: CGFloat, scale: CGFloat = 1) {
        let squares = max(1, squares)
        var best = (columns: 1, rows: squares, side: CGFloat(0))
        var fewestGaps = Int.max
        for columns in 1...squares {
            let rows = (squares + columns - 1) / columns
            let side = min(width / CGFloat(columns), Self.maximumHeight * scale / CGFloat(rows), Self.maximumSide * scale)
            let gaps = columns * rows - squares
            // 同じ大きさなら、欠けの少ない長方形、その次に横長の並びを選ぶ
            if side > best.side || (side == best.side && gaps <= fewestGaps) {
                best = (columns, rows, side)
                fewestGaps = gaps
            }
        }
        (columns, rows, side) = best
    }
}

/// 幅いっぱいに広がり、高さは並べた畳にちょうど合わせる。
private struct FittedToGrid: Layout {
    let squares: Int
    let scale: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
        return CGSize(width: width, height: TatamiGrid(squares: squares, width: width, scale: scale).height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
