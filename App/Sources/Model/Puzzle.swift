import Foundation

/// 決まった種から同じ並びを出す乱数（毎日の問題は、同じ日ならだれでも同じ）
struct SeededRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// 配達物の種類
enum MailKind: String, Codable, Sendable, CaseIterable {
    case letter   // 手紙（軽い。郵便局で持って出る）
    case express  // 速達（12:00 までに届けないと、留守で持ち帰り）
    case parcel   // 小包（船着き場で受け取る。持っている間は歩みが遅い）
}

struct Mail: Hashable, Codable, Sendable {
    var resident: Int
    var kind: MailKind
}

/// 時間の決まり（分）。朝 8:00 に出発する
enum Clock {
    static let start = 8 * 60
    /// 速達の締め切り（12:00）。出発から 240 分
    static let expressDeadline = 240
    /// 1 マス進むのにかかる時間
    static func stepCost(into ground: Ground, tool: Tool, carrying parcels: Int) -> Int? {
        let base: Int
        switch ground {
        case .deep, .tree, .lighthouse, .field, .hut: return nil
        case .shallow:
            guard tool == .boat else { return nil }
            base = 5
        case .hill:
            // 自転車は押して上る。小舟は担いで歩く
            base = tool == .bike ? 24 : (tool == .boat ? 16 : 11)
        default:
            base = tool == .bike ? 7 : (tool == .boat ? 11 : 10)
        }
        // 自転車に小包を積むとふらつく
        return base + penalty(tool) * parcels
    }
    /// 小包 1 つで 1 マスごとに増える時間（自転車はふらつく・小舟は積める）
    static func penalty(_ tool: Tool) -> Int {
        switch tool {
        case .walk: 4
        case .bike: 7
        case .boat: 5
        }
    }
    /// 日暮れまでの長さ ＝ 上手な道順 × 1.15（5 分単位に切り上げ）
    static let slack = 1.15

    static func label(_ minutes: Int) -> String {
        let t = start + minutes
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}

/// 1 日の問題
struct Puzzle: Equatable, Sendable {
    var seed: UInt64
    var mail: [Mail]
    /// 倒木（その日だけ通れないマス）
    var blocked: Set<Cell>
    /// 橋がかかっている小島
    var openIslets: Set<Int>
    /// 日暮れまでの時間（分）。上手な道順 × 1.15
    var limit: Int
    /// 上手な道順の時間と道具（解き手の答え。表示はしない）
    var best: Int
    var bestTool: Tool

    var parcels: [Mail] { mail.filter { $0.kind == .parcel } }
    var hasParcels: Bool { mail.contains { $0.kind == .parcel } }

    func mail(for resident: Int) -> Mail? { mail.first { $0.resident == resident } }

    /// 通れるか（道具・倒木・橋）
    func passable(_ cell: Cell, tool: Tool) -> Bool {
        if blocked.contains(cell) { return false }
        let g = World.ground(cell)
        if case .bridge(let n) = g { return openIslets.contains(n) }
        if let islet = World.isletOf[cell], islet != 0, !openIslets.contains(islet) { return false }
        return Clock.stepCost(into: g, tool: tool, carrying: 0) != nil
    }

    func cost(into cell: Cell, tool: Tool, carrying: Int) -> Int? {
        guard passable(cell, tool: tool) else { return nil }
        if case .bridge = World.ground(cell) { return Clock.stepCost(into: .sand, tool: tool, carrying: carrying) }
        return Clock.stepCost(into: World.ground(cell), tool: tool, carrying: carrying)
    }

    var sunsetLabel: String { Clock.label(limit) }
}

// MARK: - 道順を歩く（画面の予告と、出発したあとの歩き。テストもこれを使う）

struct Walk: Equatable, Sendable {
    struct Stop: Equatable, Sendable {
        var mail: Mail
        var at: Int        // 届けた時刻（出発からの分）
        var step: Int      // 道順の何マス目か
        var late: Bool     // 速達が締め切りを過ぎた（届かない）
    }

    var times: [Int]           // 各マスに着いた時刻（route と同じ長さ）
    var stops: [Stop]          // 届けた順
    var pickedAt: Int?         // 小包を受け取ったマス
    var valid: Bool            // 道がつながっていて通れる
    var total: Int { times.last ?? 0 }

    func delivered(in puzzle: Puzzle) -> [Mail] { stops.filter { !$0.late }.map(\.mail) }
    func missed(in puzzle: Puzzle) -> [Mail] {
        let got = Set(delivered(in: puzzle))
        return puzzle.mail.filter { !got.contains($0) }
    }
    func onTime(in puzzle: Puzzle) -> Bool { total <= puzzle.limit }
    /// 日暮れまでに全部届いた
    func perfect(in puzzle: Puzzle) -> Bool { valid && onTime(in: puzzle) && missed(in: puzzle).isEmpty }
}

enum Walker {
    /// 道順（郵便局から始まるマスの列）を歩いて、時刻と配達を出す
    static func walk(_ route: [Cell], puzzle: Puzzle, tool: Tool) -> Walk {
        var times: [Int] = [0]
        var stops: [Walk.Stop] = []
        var picked: Int?
        var carrying = 0
        var done = Set<Int>()
        var valid = route.first == World.office
        var t = 0
        var i = 1
        while i < route.count && valid {
            let prev = route[i - 1], cell = route[i]
            guard prev.isNeighbor(of: cell), let c = puzzle.cost(into: cell, tool: tool, carrying: carrying) else {
                valid = false
                break
            }
            t += c
            times.append(t)
            if cell == World.pier, picked == nil, puzzle.hasParcels {
                picked = i
                carrying = puzzle.parcels.count
            }
            if case .house(let id) = World.ground(cell), !done.contains(id), let m = puzzle.mail(for: id) {
                if m.kind != .parcel || picked != nil {
                    done.insert(id)
                    if m.kind == .parcel { carrying -= 1 }
                    stops.append(.init(mail: m, at: t, step: i, late: m.kind == .express && t > Clock.expressDeadline))
                }
            }
            i += 1
        }
        return Walk(times: times, stops: stops, pickedAt: picked, valid: valid)
    }
}

// MARK: - 解き手（日暮れの時刻を決めるのと、テストに使う）

enum Solver {
    /// 道の地図：ある所から全部のマスへの、いちばん早い道（荷の数ごと）
    struct Paths {
        var dist: [Cell: Int]
        var prev: [Cell: Cell]

        func route(to goal: Cell) -> [Cell]? {
            guard dist[goal] != nil else { return nil }
            var out = [goal]
            var cur = goal
            while let p = prev[cur] { out.append(p); cur = p }
            return out.reversed()
        }
    }

    static func paths(from start: Cell, puzzle: Puzzle, tool: Tool, carrying: Int, avoid: Set<Cell> = []) -> Paths {
        var dist: [Cell: Int] = [start: 0]
        var prev: [Cell: Cell] = [:]
        var open: [(Int, Cell)] = [(0, start)]
        var closed = Set<Cell>()
        while !open.isEmpty {
            var bi = 0
            for k in 1..<open.count where open[k].0 < open[bi].0 || (open[k].0 == open[bi].0 && open[k].1 < open[bi].1) { bi = k }
            let (d, cell) = open.remove(at: bi)
            if closed.contains(cell) { continue }
            closed.insert(cell)
            // 途中で寄りたくない所（船着き場など）は通り抜けない
            if cell != start && avoid.contains(cell) { continue }
            for next in cell.neighbors {
                guard let c = puzzle.cost(into: next, tool: tool, carrying: carrying) else { continue }
                let nd = d + c
                if dist[next] == nil || nd < dist[next]! || (nd == dist[next]! && cell < prev[next]!) {
                    dist[next] = nd
                    prev[next] = cell
                    open.append((nd, next))
                }
            }
        }
        return Paths(dist: dist, prev: prev)
    }

    /// 寄る順番の決まり
    enum Order: Sendable {
        case any            // 自由（いちばん上手な道順）
        case expressLast    // 速達を最後に回す
        case pierFirst      // 小包を最初に受け取る
        case pierLast       // 小包は手紙と速達を全部配ってから受け取る
    }

    struct Answer: Sendable {
        var time: Int
        var route: [Cell]
        var tool: Tool
        var order: [Int]   // 寄った所（-1 は船着き場、0 以上は住人）
    }

    /// 寄る所の全部の順番から、いちばん早いものを探す（配達先 8 か所 + 船着き場まで）。
    /// 速達の締め切りを守れない順番は除く（expressLast のときは、守れないことを確かめるために除かない）
    static func solve(_ puzzle: Puzzle, tool: Tool, order: Order = .any) -> Answer? {
        let targets = puzzle.mail
        let n = targets.count
        let usesPier = puzzle.hasParcels
        let maxLoad = puzzle.parcels.count
        // 地点：0..n-1 = 住人、n = 船着き場、n+1 = 郵便局
        var points = targets.map { World.house(of: $0.resident) }
        points.append(World.pier)
        points.append(World.office)
        // 荷の数ごとの、地点から地点への道（船着き場は受け取るときだけ通る）
        var table: [[Paths]] = []
        for load in 0...maxLoad {
            let avoid: Set<Cell> = (load == 0 && usesPier) ? [World.pier] : []
            table.append(points.map { paths(from: $0, puzzle: puzzle, tool: tool, carrying: load, avoid: avoid) })
        }
        let parcelBits = targets.enumerated().reduce(0) { $1.element.kind == .parcel ? $0 | (1 << $1.offset) : $0 }
        let expressBits = targets.enumerated().reduce(0) { $1.element.kind == .express ? $0 | (1 << $1.offset) : $0 }
        let full = (1 << n) - 1
        // 状態：配った組・受け取ったか・いまいる地点
        struct Key: Hashable { var mask: Int; var picked: Bool; var at: Int }
        struct Val { var time: Int; var from: Key?; }
        var best: [Key: Val] = [Key(mask: 0, picked: !usesPier, at: n + 1): Val(time: 0, from: nil)]
        var layer: [Key] = [Key(mask: 0, picked: !usesPier, at: n + 1)]
        var finals: [Key] = []
        while !layer.isEmpty {
            var nextLayer: [Key: Bool] = [:]
            for key in layer.sorted(by: { ($0.mask, $0.at, $0.picked ? 1 : 0) < ($1.mask, $1.at, $1.picked ? 1 : 0) }) {
                guard let v = best[key] else { continue }
                if key.mask == full && key.picked { finals.append(key); continue }
                let load = key.picked ? (parcelBits & ~key.mask).nonzeroBitCount : 0
                let here = table[load][key.at]
                var moves: [(Int, Int, Bool)] = []  // (地点, 新しい mask, picked)
                if !key.picked {
                    var ok = true
                    if order == .pierFirst && key.mask != 0 { ok = false }
                    if order == .pierLast && (key.mask | parcelBits) != full { ok = false }
                    if ok { moves.append((n, key.mask, true)) }
                }
                for i in 0..<n where key.mask & (1 << i) == 0 {
                    if parcelBits & (1 << i) != 0 && !key.picked { continue }
                    if order == .pierFirst && !key.picked { continue }
                    if order == .expressLast && expressBits & (1 << i) != 0 && (key.mask | expressBits) != full { continue }
                    moves.append((i, key.mask | (1 << i), key.picked))
                }
                for (p, mask, picked) in moves {
                    guard let d = here.dist[points[p]] else { continue }
                    let t = v.time + d
                    if p < n, targets[p].kind == .express, t > Clock.expressDeadline, order != .expressLast { continue }
                    let nk = Key(mask: mask, picked: picked, at: p)
                    if best[nk] == nil || t < best[nk]!.time {
                        best[nk] = Val(time: t, from: key)
                        nextLayer[nk] = true
                    }
                }
            }
            layer = Array(nextLayer.keys)
        }
        guard let end = finals.min(by: { best[$0]!.time < best[$1]!.time || (best[$0]!.time == best[$1]!.time && $0.at < $1.at) }) else { return nil }
        // 道順をつなげる
        var chain: [Key] = []
        var cur: Key? = end
        while let k = cur { chain.append(k); cur = best[k]!.from }
        chain.reverse()
        var route = [World.office]
        var order: [Int] = []
        for (a, b) in zip(chain, chain.dropFirst()) {
            let load = a.picked ? (parcelBits & ~a.mask).nonzeroBitCount : 0
            guard let leg = table[load][a.at].route(to: points[b.at]) else { return nil }
            route.append(contentsOf: leg.dropFirst())
            order.append(b.at == n ? -1 : targets[b.at].resident)
        }
        let walk = Walker.walk(route, puzzle: puzzle, tool: tool)
        return Answer(time: walk.total, route: route, tool: tool, order: order)
    }

    /// 道具を全部ためして、いちばん早い答え
    static func bestAnswer(_ puzzle: Puzzle, order: Order = .any) -> Answer? {
        Tool.allCases.compactMap { solve(puzzle, tool: $0, order: order) }.min { $0.time < $1.time }
    }

    /// 近い順に回るだけの解き手（いちばん近い所へ行く。小包は船着き場が近ければ受け取る）
    static func greedy(_ puzzle: Puzzle, tool: Tool) -> [Cell] {
        var route = [World.office]
        var left = Set(puzzle.mail.map(\.resident))
        var picked = !puzzle.hasParcels
        var carrying = 0
        var here = World.office
        while !left.isEmpty || !picked {
            let p = paths(from: here, puzzle: puzzle, tool: tool, carrying: carrying, avoid: picked ? [] : [World.pier])
            var choices: [(Int, Cell)] = []
            if !picked, let d = p.dist[World.pier] { choices.append((d, World.pier)) }
            for id in left {
                if puzzle.mail(for: id)?.kind == .parcel && !picked { continue }
                if let d = p.dist[World.house(of: id)] { choices.append((d, World.house(of: id))) }
            }
            guard let next = choices.min(by: { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }), let leg = p.route(to: next.1) else { break }
            route.append(contentsOf: leg.dropFirst())
            here = next.1
            if next.1 == World.pier { picked = true; carrying = puzzle.parcels.count }
            if case .house(let id) = World.ground(next.1) {
                left.remove(id)
                if puzzle.mail(for: id)?.kind == .parcel { carrying -= 1 }
            }
        }
        return route
    }
}

// MARK: - 問題を作る

enum PuzzleMaker {
    /// 日付（yyyymmdd）から種を作る
    static func seed(day: Int) -> UInt64 { UInt64(day) &* 2_654_435_761 &+ 97 }

    /// 開いている小島に住む住人
    static func residents(open: Set<Int>) -> [Int] {
        (0..<24).filter { id in
            let islet = World.islet(ofResident: id)
            return islet == 0 || open.contains(islet)
        }
    }

    /// 配達先の数：本島だけなら 6、小島が開くほど増えて最大 8
    static func targetCount(open: Set<Int>) -> Int { open.isEmpty || open.contains(where: { $0 >= 4 }) ? 6 : 7 }

    static func make(seed: UInt64, open: Set<Int>) -> Puzzle {
        var rng = SeededRandom(seed: seed)
        var fallback: Puzzle?
        for _ in 0..<60 {
            guard let p = attempt(&rng, seed: seed, open: open) else { continue }
            if fallback == nil { fallback = p }
            // 速達を後回しにすると必ず 1 通残る問題だけにする（惜しい）
            if let late = Solver.bestAnswer(p, order: .expressLast) {
                let walk = Walker.walk(late.route, puzzle: p, tool: late.tool)
                if walk.stops.contains(where: \.late) { return p }
            } else {
                return p
            }
        }
        return fallback!
    }

    private static func attempt(_ rng: inout SeededRandom, seed: UInt64, open: Set<Int>) -> Puzzle? {
        // その日に回る小島は 1 つ（全部の小島を 1 日で回ると日が暮れる）
        let today = Set(open.sorted().shuffled(using: &rng).prefix(1))
        let pool = residents(open: today).shuffled(using: &rng)
        let n = targetCount(open: today)
        var chosen = Array(pool.prefix(n))
        // 回る小島には、少なくとも 1 通ある
        for islet in today.sorted() where !chosen.contains(where: { World.islet(ofResident: $0) == islet }) {
            if let id = pool.first(where: { World.islet(ofResident: $0) == islet }), let k = chosen.firstIndex(where: { World.islet(ofResident: $0) == 0 }) {
                chosen[k] = id
            }
        }
        let parcels = n >= 7 ? 2 : (Int.random(in: 0..<3, using: &rng) == 0 ? 1 : 2)
        let express = n >= 8 ? 2 : 1
        var mail: [Mail] = []
        for (i, id) in chosen.enumerated() {
            let kind: MailKind = i < express ? .express : (i < express + parcels ? .parcel : .letter)
            mail.append(Mail(resident: id, kind: kind))
        }
        mail.sort { $0.resident < $1.resident }
        // 倒木：本島の草地・砂浜に 0〜2 本
        var blocked = Set<Cell>()
        let spots = World.allCells.filter {
            World.isletOf[$0] == 0 && [Ground.grass, .sand].contains(World.ground($0))
                && $0.distance(to: World.office) > 1 && $0.distance(to: World.pier) > 1
        }
        for _ in 0..<Int.random(in: 0...2, using: &rng) {
            if let s = spots.randomElement(using: &rng) { blocked.insert(s) }
        }
        var p = Puzzle(seed: seed, mail: mail, blocked: blocked, openIslets: open, limit: 0, best: 0, bestTool: .walk)
        // 歩いて全部に行けること
        let reach = Solver.paths(from: World.office, puzzle: p, tool: .walk, carrying: 0)
        for m in mail where reach.dist[World.house(of: m.resident)] == nil { return nil }
        if p.hasParcels && reach.dist[World.pier] == nil { return nil }
        guard let best = Solver.bestAnswer(p) else { return nil }
        p.best = best.time
        p.bestTool = best.tool
        p.limit = Int((Double(best.time) * Clock.slack / 5).rounded(.up)) * 5
        return p
    }
}
