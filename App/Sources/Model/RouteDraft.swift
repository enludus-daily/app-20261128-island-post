import Foundation

/// 指でなぞっている道順。郵便局から始まり、1 マスずつ吸いつく。
/// 離れたマスに指が飛んだら、いちばん短い道（マスの数）でつなぐ。1 つ前のマスに戻ると消える
struct RouteDraft: Equatable, Sendable {
    private(set) var cells: [Cell] = [World.office]
    /// なぞり始めた位置（「1 つ戻る」で、最後のなぞりを消す）
    private(set) var strokes: [Int] = []

    var isEmpty: Bool { cells.count <= 1 }
    var last: Cell { cells.last ?? World.office }

    mutating func beginStroke() { strokes.append(cells.count) }

    mutating func endStroke() {
        // 何も足さなかったなぞりは残さない
        if let s = strokes.last, s >= cells.count { strokes.removeLast() }
    }

    /// 指がマスに来た
    @discardableResult
    mutating func touch(_ cell: Cell, puzzle: Puzzle, tool: Tool) -> Bool {
        guard cell != last else { return false }
        // 1 つ前のマスに戻ったら、最後のマスを消す（なぞり始めより前は消さない）
        if cells.count >= 2, cells[cells.count - 2] == cell {
            let floor = strokes.last ?? 1
            if cells.count - 1 >= max(1, floor) {
                cells.removeLast()
                return true
            }
            return false
        }
        guard puzzle.passable(cell, tool: tool) || cell == World.office else { return false }
        if cell.isNeighbor(of: last) {
            cells.append(cell)
            return true
        }
        guard let path = RouteDraft.shortest(from: last, to: cell, puzzle: puzzle, tool: tool), path.count <= 14 else { return false }
        cells.append(contentsOf: path.dropFirst())
        return true
    }

    /// 1 つ戻る（最後のなぞりを消す）
    mutating func undo() {
        guard let s = strokes.popLast() else {
            if cells.count > 1 { cells.removeLast() }
            return
        }
        cells.removeSubrange(max(1, s)..<cells.count)
    }

    mutating func clear() {
        cells = [World.office]
        strokes = []
    }

    /// 道具を変えて通れなくなったマスがあれば、そこから先を消す
    mutating func trim(puzzle: Puzzle, tool: Tool) {
        for (i, cell) in cells.enumerated() where i > 0 && !puzzle.passable(cell, tool: tool) {
            cells.removeSubrange(i..<cells.count)
            strokes = strokes.filter { $0 < i }
            return
        }
    }

    /// 道順をそのまま入れる（見本・デモ・撮影）
    mutating func set(_ route: [Cell]) {
        cells = route.isEmpty ? [World.office] : route
        strokes = []
    }

    /// マスの数でいちばん短い道
    static func shortest(from a: Cell, to b: Cell, puzzle: Puzzle, tool: Tool) -> [Cell]? {
        var prev: [Cell: Cell] = [:]
        var seen: Set<Cell> = [a]
        var queue = [a]
        var head = 0
        while head < queue.count {
            let cell = queue[head]; head += 1
            if cell == b { break }
            for next in cell.neighbors where !seen.contains(next) && puzzle.passable(next, tool: tool) {
                seen.insert(next)
                prev[next] = cell
                queue.append(next)
            }
        }
        guard seen.contains(b) else { return nil }
        var out = [b]
        var cur = b
        while let p = prev[cur] { out.append(p); cur = p }
        return out.reversed()
    }
}
