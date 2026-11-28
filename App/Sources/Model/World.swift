import Foundation

/// マス目の位置（行・列）
struct Cell: Hashable, Codable, Sendable, Comparable {
    var r: Int
    var c: Int

    init(_ r: Int, _ c: Int) { self.r = r; self.c = c }

    static func < (a: Cell, b: Cell) -> Bool { a.r != b.r ? a.r < b.r : a.c < b.c }

    var neighbors: [Cell] { [Cell(r - 1, c), Cell(r + 1, c), Cell(r, c - 1), Cell(r, c + 1)] }

    func isNeighbor(of other: Cell) -> Bool { abs(r - other.r) + abs(c - other.c) == 1 }

    func distance(to other: Cell) -> Int { abs(r - other.r) + abs(c - other.c) }
}

/// マスの種類
enum Ground: Equatable, Sendable {
    case deep        // 深い海（だれも通れない）
    case shallow     // 浅瀬（小舟だけ通れる）
    case sand        // 砂浜
    case grass       // 草地
    case hill        // 坂（歩みが遅い。自転車は押して歩く）
    case tree        // 木（通れない）
    case lighthouse  // 灯台（通れない）
    case field       // 畑（通れない）
    case hut         // 漁師小屋（通れない）
    case office      // 郵便局（出発する所）
    case pier        // 船着き場（小包が届く所）
    case house(Int)  // 住人の家（住人の番号）
    case bridge(Int) // 橋（小島の番号。かかっていなければ通れない）

    var isLand: Bool {
        switch self {
        case .deep, .shallow, .bridge: false
        default: true
        }
    }

    /// 物があって通れないマス
    var isSolid: Bool {
        switch self {
        case .tree, .lighthouse, .field, .hut, .deep: true
        default: false
        }
    }
}

/// 道具（1 日に 1 つ選ぶ）
enum Tool: String, CaseIterable, Codable, Sendable {
    case walk, bike, boat
}

/// 島と小島。地図は手で描いた 1 枚（住人の家は毎日同じ所にある）
enum World {
    static let rows = 23
    static let cols = 17

    /// 凡例：~ 深い海 / - 浅瀬 / . 砂 / , 草 / ^ 坂 / T 木 / L 灯台 / F 畑 / B 漁師小屋 / P 郵便局 / D 船着き場 / a〜x 住人の家 / 1〜8 橋
    static let map: [String] = [
        "~~~~~~~~~~~~~~~~~",
        "~~m,T~~~~~~~T,o~~",
        "~~,.n~~.L.~~p.,~~",
        "~~T,.~~,i,~~.,T~~",
        "~~~~4~~.,.~~5~~~~",
        "~~~~4~~~1~~~5~~~~",
        "~~~~4~~~1~~~5~~~~",
        "~~~~.a,.,^^,.~~~~",
        "~~~-,,T,b,^c,-~~~",
        "~~~-d,,P,^T,,~j,F",
        "B.,~,,^,,,,e,2,,F",
        "l,,3,^^,.,.,,~Fk,",
        "B..~f^,.--.g,~~~~",
        "~~~-,T.D---^,-~~~",
        "~~~-h.-----.,~~~~",
        "~~~~..-~~~-..~~~~",
        "~~~~6~~~~~~~8~~~~",
        "~~~~6~~~~~~~8~~~~",
        "~~T,q~~~~~~v.,~~~",
        "~~r,.~~t,T~,^w~~~",
        "~~,s.77.,u~x,T~~~",
        "~~~~~~~T.,~~~~~~~",
        "~~~~~~~~~~~~~~~~~",
    ]

    static let grid: [[Ground]] = map.map { row in
        row.map { ch -> Ground in
            switch ch {
            case "~": .deep
            case "-": .shallow
            case ".": .sand
            case ",": .grass
            case "^": .hill
            case "T": .tree
            case "L": .lighthouse
            case "F": .field
            case "B": .hut
            case "P": .office
            case "D": .pier
            case "1"..."8": .bridge(Int(String(ch))!)
            default:
                if let v = ch.asciiValue, v >= 97, v <= 120 { .house(Int(v) - 97) } else { .deep }
            }
        }
    }

    static func ground(_ cell: Cell) -> Ground {
        guard cell.r >= 0, cell.r < rows, cell.c >= 0, cell.c < cols else { return .deep }
        return grid[cell.r][cell.c]
    }

    static let office: Cell = find { $0 == .office }!
    static let pier: Cell = find { $0 == .pier }!

    static func house(of resident: Int) -> Cell { houses[resident] }

    static let houses: [Cell] = (0..<24).map { id in find { $0 == .house(id) }! }

    static func find(_ match: (Ground) -> Bool) -> Cell? {
        for r in 0..<rows { for c in 0..<cols where match(grid[r][c]) { return Cell(r, c) } }
        return nil
    }

    static var allCells: [Cell] {
        (0..<rows).flatMap { r in (0..<cols).map { Cell(r, $0) } }
    }

    /// そのマスがある小島（0 は本島、1〜8 は小島。海は nil）
    static let isletOf: [Cell: Int] = {
        var out: [Cell: Int] = [:]
        // 橋を通らずに陸を塗る。郵便局から塗った所が本島
        func fill(from start: Cell, id: Int) {
            var stack = [start]
            while let cell = stack.popLast() {
                guard out[cell] == nil else { continue }
                let g = ground(cell)
                guard g.isLand || g == .shallow else { continue }
                out[cell] = id
                stack.append(contentsOf: cell.neighbors)
            }
        }
        fill(from: office, id: 0)
        // 橋の向こう側の陸を、その橋の番号の小島にする
        for cell in allCells {
            if case .bridge(let n) = ground(cell) {
                out[cell] = n
                for next in cell.neighbors where out[next] == nil && ground(next).isLand {
                    fill(from: next, id: n)
                }
            }
        }
        return out
    }()

    /// 住人が住んでいる小島
    static func islet(ofResident id: Int) -> Int { isletOf[houses[id]] ?? 0 }

    /// 小島の順番（橋がかかる順）。1〜3 は無料、4〜8 は Pro
    static let isletOrder = [1, 2, 3, 4, 5, 6, 7, 8]
    static let freeIslets: Set<Int> = [1, 2, 3]

    /// 橋がかかるのに要る、仲良し度の合計
    static func bridgeCost(_ islet: Int) -> Int {
        [0, 12, 30, 55, 80, 110, 140, 175, 210][islet]
    }
}
