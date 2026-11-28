import SwiftUI

/// 地図のどこを見せるか（開いている島と、次に開く小島が入る範囲 + 海 1 マス）
struct Viewport: Equatable {
    var r0: Int, r1: Int, c0: Int, c1: Int
    var rows: Int { r1 - r0 + 1 }
    var cols: Int { c1 - c0 + 1 }

    static func around(open: Set<Int>, teaser: Int?) -> Viewport {
        var show = open.union([0])
        if let teaser { show.insert(teaser) }
        let cells = World.isletOf.filter { show.contains($0.value) }.map(\.key)
        let r0 = max(0, (cells.map(\.r).min() ?? 0) - 1)
        let r1 = min(World.rows - 1, (cells.map(\.r).max() ?? World.rows - 1) + 1)
        let c0 = max(0, (cells.map(\.c).min() ?? 0) - 1)
        let c1 = min(World.cols - 1, (cells.map(\.c).max() ?? World.cols - 1) + 1)
        return Viewport(r0: r0, r1: r1, c0: c0, c1: c1)
    }

    func tile(in size: CGSize) -> CGFloat { min(size.width / CGFloat(cols), size.height / CGFloat(rows)) }

    func origin(in size: CGSize) -> CGPoint {
        let s = tile(in: size)
        return CGPoint(x: (size.width - s * CGFloat(cols)) / 2, y: (size.height - s * CGFloat(rows)) / 2)
    }

    func rect(_ cell: Cell, in size: CGSize) -> CGRect {
        let s = tile(in: size), o = origin(in: size)
        return CGRect(x: o.x + CGFloat(cell.c - c0) * s, y: o.y + CGFloat(cell.r - r0) * s, width: s, height: s)
    }

    func center(_ cell: Cell, in size: CGSize) -> CGPoint {
        let r = rect(cell, in: size)
        return CGPoint(x: r.midX, y: r.midY)
    }

    func cell(at p: CGPoint, in size: CGSize) -> Cell? {
        let s = tile(in: size), o = origin(in: size)
        let c = Int(floor((p.x - o.x) / s)) + c0
        let r = Int(floor((p.y - o.y) / s)) + r0
        guard r >= r0, r <= r1, c >= c0, c <= c1 else { return nil }
        return Cell(r, c)
    }

    func contains(_ cell: Cell) -> Bool { cell.r >= r0 && cell.r <= r1 && cell.c >= c0 && cell.c <= c1 }
}

/// 止まっている島（1 回だけ描く。変わるのは道順と郵便屋さんだけ）
struct IslandBase: View, Equatable {
    var viewport: Viewport
    var open: Set<Int>
    var blocked: Set<Cell>
    /// 今日の郵便がある家（目印を立てる）
    var marks: [Int: MailKind]
    var showPier: Bool

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
            IslandPainter(viewport: viewport, open: open, blocked: blocked, marks: marks, showPier: showPier, size: size).paint(&ctx)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct IslandPainter {
    let viewport: Viewport
    let open: Set<Int>
    let blocked: Set<Cell>
    let marks: [Int: MailKind]
    let showPier: Bool
    let size: CGSize

    var s: CGFloat { viewport.tile(in: size) }

    func visible(_ cell: Cell) -> Bool {
        guard let islet = World.isletOf[cell] else { return true }
        return islet == 0 || open.contains(islet)
    }

    func ground(_ cell: Cell) -> Ground { World.ground(cell) }

    func paint(_ ctx: inout GraphicsContext) {
        let full = CGRect(origin: .zero, size: size)
        // 海：沖は濃く、島のまわりは明るいラグーン
        ctx.fill(Path(full), with: .linearGradient(Gradient(colors: [Theme.seaLight, Theme.sea, Theme.seaFar]),
                                                   startPoint: CGPoint(x: size.width / 2, y: 0), endPoint: CGPoint(x: size.width / 2, y: size.height)))
        let cells = World.allCells.filter { viewport.contains($0) }
        // 陸のまわりの明るい海（2 マスまで）
        for cell in cells where !ground(cell).isLand {
            let near = World.allCells.lazy.filter { $0.distance(to: cell) <= 2 && World.ground($0).isLand }.first
            if near != nil {
                let r = viewport.rect(cell, in: size)
                ctx.fill(Path(roundedRect: r.insetBy(dx: -s * 0.15, dy: -s * 0.15), cornerRadius: s * 0.5), with: .color(Theme.seaLight.opacity(0.35)))
            }
        }
        // 浅瀬
        for cell in cells where ground(cell) == .shallow {
            blob(&ctx, cell, color: Theme.shallow, grow: s * 0.06) { World.ground($0) == .shallow || World.ground($0).isLand }
            let r = viewport.rect(cell, in: size)
            var ripple = Path()
            ripple.move(to: CGPoint(x: r.minX + s * 0.2, y: r.midY))
            ripple.addQuadCurve(to: CGPoint(x: r.minX + s * 0.5, y: r.midY), control: CGPoint(x: r.minX + s * 0.35, y: r.midY - s * 0.12))
            ripple.addQuadCurve(to: CGPoint(x: r.minX + s * 0.8, y: r.midY), control: CGPoint(x: r.minX + s * 0.65, y: r.midY + s * 0.12))
            ctx.stroke(ripple, with: .color(Theme.foam.opacity(0.7)), lineWidth: max(1, s * 0.05))
        }
        let landCells = cells.filter { ground($0).isLand }
        // 波打ち際の白い泡 → 砂浜
        for cell in landCells { blob(&ctx, cell, color: Theme.foam.opacity(0.9), grow: s * 0.12) { World.ground($0).isLand } }
        for cell in landCells { blob(&ctx, cell, color: Theme.sand, grow: 0) { World.ground($0).isLand } }
        // 草地（砂浜を縁に残す）
        let green: (Cell) -> Bool = { c in
            switch World.ground(c) {
            case .grass, .hill, .tree, .house, .office, .field, .lighthouse: true
            default: false
            }
        }
        for cell in landCells where green(cell) { blob(&ctx, cell, color: Theme.grass, grow: 0, merge: green) }
        // 草の模様（決まった位置に短い線）
        for cell in landCells where ground(cell) == .grass {
            let r = viewport.rect(cell, in: size)
            let k = CGFloat((cell.r * 7 + cell.c * 3) % 5) / 5
            for i in 0..<2 {
                let x = r.minX + s * (0.25 + 0.45 * CGFloat(i) + k * 0.1), y = r.minY + s * (0.35 + 0.3 * CGFloat(i))
                var tuft = Path()
                tuft.move(to: CGPoint(x: x - s * 0.06, y: y)); tuft.addLine(to: CGPoint(x: x, y: y - s * 0.1)); tuft.addLine(to: CGPoint(x: x + s * 0.06, y: y))
                ctx.stroke(tuft, with: .color(Theme.grassDeep.opacity(0.7)), style: StrokeStyle(lineWidth: max(1, s * 0.04), lineCap: .round, lineJoin: .round))
            }
        }
        // 坂（等高線）
        for cell in landCells where ground(cell) == .hill {
            let r = viewport.rect(cell, in: size)
            ctx.fill(Path(roundedRect: r.insetBy(dx: s * 0.04, dy: s * 0.04), cornerRadius: s * 0.3), with: .color(Theme.hill))
            for k in 1...3 {
                let inset = s * 0.1 * CGFloat(k)
                ctx.stroke(Path(ellipseIn: r.insetBy(dx: inset, dy: inset * 0.9)), with: .color(Theme.hillLine.opacity(0.55)), lineWidth: max(1, s * 0.035))
            }
        }
        // 橋
        for cell in cells {
            guard case .bridge(let n) = ground(cell) else { continue }
            drawBridge(&ctx, cell, open: open.contains(n))
        }
        // 物（影 → 本体）
        for cell in cells {
            let r = viewport.rect(cell, in: size)
            switch ground(cell) {
            case .tree: palm(&ctx, r)
            case .lighthouse: lighthouse(&ctx, r)
            case .field: field(&ctx, r)
            case .hut: hut(&ctx, r)
            case .office: office(&ctx, r)
            case .pier: pier(&ctx, r)
            case .house(let id): house(&ctx, r, roof: Color(hex: Residents.get(id).roof), mark: marks[id])
            default: break
            }
        }
        for cell in blocked where viewport.contains(cell) { fallenTree(&ctx, viewport.rect(cell, in: size)) }
        // まだ橋がかかっていない小島は霧の中
        for cell in cells where !visible(cell) {
            let r = viewport.rect(cell, in: size).insetBy(dx: -1, dy: -1)
            ctx.fill(Path(r), with: .color(Color.white.opacity(0.55)))
        }
    }

    /// 角の丸いマスを、同じ種類のとなりとつないで塗る（島の形がなめらかになる）
    func blob(_ ctx: inout GraphicsContext, _ cell: Cell, color: Color, grow: CGFloat, merge: (Cell) -> Bool) {
        let base = viewport.rect(cell, in: size)
        let r = base.insetBy(dx: -grow, dy: -grow)
        var p = Path(roundedRect: r, cornerRadius: s * 0.38)
        // となりへのつなぎは、マスの境目を 1pt こえて重ねる（すき間の線を出さない）
        let o: CGFloat = 1
        let right = merge(Cell(cell.r, cell.c + 1)), left = merge(Cell(cell.r, cell.c - 1))
        let down = merge(Cell(cell.r + 1, cell.c)), up = merge(Cell(cell.r - 1, cell.c))
        if right { p.addRect(CGRect(x: base.midX, y: r.minY, width: base.maxX - base.midX + o, height: r.height)) }
        if left { p.addRect(CGRect(x: base.minX - o, y: r.minY, width: base.midX - base.minX + o, height: r.height)) }
        if down { p.addRect(CGRect(x: r.minX, y: base.midY, width: r.width, height: base.maxY - base.midY + o)) }
        if up { p.addRect(CGRect(x: r.minX, y: base.minY - o, width: r.width, height: base.midY - base.minY + o)) }
        // 4 つ角がそろっていれば角も埋める
        for (dr, dc) in [(-1, -1), (-1, 1), (1, -1), (1, 1)] {
            let side1 = dr < 0 ? up : down, side2 = dc < 0 ? left : right
            if side1 && side2 && merge(Cell(cell.r + dr, cell.c + dc)) {
                let x = dc < 0 ? base.minX - o : base.midX
                let y = dr < 0 ? base.minY - o : base.midY
                p.addRect(CGRect(x: x, y: y, width: base.width / 2 + o, height: base.height / 2 + o))
            }
        }
        ctx.fill(p, with: .color(color))
    }

    func shadow(_ ctx: inout GraphicsContext, _ r: CGRect, scale: CGFloat = 0.7) {
        let w = r.width * scale
        ctx.fill(Path(ellipseIn: CGRect(x: r.midX - w / 2 + s * 0.06, y: r.maxY - s * 0.26, width: w, height: s * 0.2)), with: .color(Theme.seaFar.opacity(0.18)))
    }

    func palm(_ ctx: inout GraphicsContext, _ r: CGRect) {
        shadow(&ctx, r, scale: 0.8)
        var trunk = Path()
        trunk.move(to: CGPoint(x: r.midX + s * 0.05, y: r.maxY - s * 0.2))
        trunk.addQuadCurve(to: CGPoint(x: r.midX - s * 0.02, y: r.midY - s * 0.05), control: CGPoint(x: r.midX + s * 0.14, y: r.midY + s * 0.1))
        ctx.stroke(trunk, with: .color(Theme.trunk), style: StrokeStyle(lineWidth: s * 0.1, lineCap: .round))
        let top = CGPoint(x: r.midX - s * 0.02, y: r.midY - s * 0.08)
        for i in 0..<6 {
            let a = Double(i) / 6 * 2 * .pi + 0.3
            var leaf = Path()
            leaf.move(to: top)
            let tip = CGPoint(x: top.x + cos(a) * s * 0.4, y: top.y + sin(a) * s * 0.3)
            leaf.addQuadCurve(to: tip, control: CGPoint(x: top.x + cos(a - 0.5) * s * 0.3, y: top.y + sin(a - 0.5) * s * 0.3 - s * 0.05))
            leaf.addQuadCurve(to: top, control: CGPoint(x: top.x + cos(a + 0.4) * s * 0.18, y: top.y + sin(a + 0.4) * s * 0.18))
            ctx.fill(leaf, with: .color(i % 2 == 0 ? Theme.leaf : Theme.leafDeep))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: top.x - s * 0.05, y: top.y - s * 0.02, width: s * 0.1, height: s * 0.1)), with: .color(Theme.trunk))
    }

    func house(_ ctx: inout GraphicsContext, _ r: CGRect, roof: Color, mark: MailKind?) {
        shadow(&ctx, r, scale: 0.8)
        let w = s * 0.7, body = CGRect(x: r.midX - w / 2, y: r.midY - s * 0.1, width: w, height: s * 0.42)
        ctx.fill(Path(roundedRect: body, cornerRadius: s * 0.06), with: .color(Theme.wall))
        ctx.stroke(Path(roundedRect: body, cornerRadius: s * 0.06), with: .color(Theme.inkFaint.opacity(0.35)), lineWidth: max(0.5, s * 0.025))
        var top = Path()
        top.move(to: CGPoint(x: body.minX - s * 0.08, y: body.minY + s * 0.04))
        top.addLine(to: CGPoint(x: r.midX, y: r.minY + s * 0.08))
        top.addLine(to: CGPoint(x: body.maxX + s * 0.08, y: body.minY + s * 0.04))
        top.closeSubpath()
        ctx.fill(top, with: .color(roof))
        ctx.fill(Path(roundedRect: CGRect(x: r.midX - s * 0.08, y: body.maxY - s * 0.2, width: s * 0.16, height: s * 0.2), cornerRadius: s * 0.04), with: .color(roof.opacity(0.75)))
        ctx.fill(Path(roundedRect: CGRect(x: body.minX + s * 0.07, y: body.minY + s * 0.1, width: s * 0.13, height: s * 0.11), cornerRadius: s * 0.02), with: .color(Theme.seaLight.opacity(0.8)))
        if let mark { mailMark(&ctx, CGPoint(x: r.maxX - s * 0.12, y: r.minY + s * 0.12), kind: mark) }
    }

    /// 今日の郵便の目印（手紙＝青い封筒・速達＝赤い封筒・小包＝茶色の箱）
    func mailMark(_ ctx: inout GraphicsContext, _ c: CGPoint, kind: MailKind) {
        let d = s * 0.42
        let disc = CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
        ctx.fill(Path(ellipseIn: disc.offsetBy(dx: 0, dy: s * 0.03)), with: .color(Theme.seaFar.opacity(0.25)))
        ctx.fill(Path(ellipseIn: disc), with: .color(.white))
        ctx.stroke(Path(ellipseIn: disc), with: .color(Theme.color(kind)), lineWidth: max(1, s * 0.05))
        MailGlyph.draw(&ctx, kind: kind, in: disc.insetBy(dx: d * 0.2, dy: d * 0.22))
    }

    func office(_ ctx: inout GraphicsContext, _ r: CGRect) {
        shadow(&ctx, r, scale: 1)
        let body = CGRect(x: r.minX + s * 0.06, y: r.midY - s * 0.12, width: s * 0.88, height: s * 0.48)
        ctx.fill(Path(roundedRect: body, cornerRadius: s * 0.06), with: .color(Theme.wall))
        var roof = Path()
        roof.addRoundedRect(in: CGRect(x: r.minX - s * 0.02, y: r.minY + s * 0.05, width: s * 1.04, height: s * 0.36), cornerSize: CGSize(width: s * 0.1, height: s * 0.1))
        ctx.fill(roof, with: .color(Theme.post))
        ctx.fill(Path(CGRect(x: r.minX - s * 0.02, y: r.minY + s * 0.3, width: s * 1.04, height: s * 0.06)), with: .color(Theme.postDeep))
        // 〒 の印
        var mark = Path()
        let mx = r.midX, my = r.minY + s * 0.18
        mark.move(to: CGPoint(x: mx - s * 0.12, y: my - s * 0.06)); mark.addLine(to: CGPoint(x: mx + s * 0.12, y: my - s * 0.06))
        mark.move(to: CGPoint(x: mx - s * 0.12, y: my)); mark.addLine(to: CGPoint(x: mx + s * 0.12, y: my))
        mark.move(to: CGPoint(x: mx, y: my)); mark.addLine(to: CGPoint(x: mx, y: my + s * 0.1))
        ctx.stroke(mark, with: .color(.white), style: StrokeStyle(lineWidth: max(1, s * 0.045), lineCap: .round))
        ctx.fill(Path(roundedRect: CGRect(x: r.midX - s * 0.1, y: body.maxY - s * 0.22, width: s * 0.2, height: s * 0.22), cornerRadius: s * 0.04), with: .color(Theme.postDeep.opacity(0.8)))
        // 赤いポスト
        let box = CGRect(x: r.maxX - s * 0.2, y: r.maxY - s * 0.36, width: s * 0.16, height: s * 0.3)
        ctx.fill(Path(roundedRect: box, cornerRadius: s * 0.07), with: .color(Theme.post))
        ctx.fill(Path(CGRect(x: box.minX + s * 0.03, y: box.minY + s * 0.08, width: s * 0.1, height: s * 0.025)), with: .color(Theme.ink))
    }

    func pier(_ ctx: inout GraphicsContext, _ r: CGRect) {
        // 浅瀬へのびる板
        for i in 0..<4 {
            let plank = CGRect(x: r.minX + s * 0.1 + CGFloat(i) * s * 0.22, y: r.minY + s * 0.18, width: s * 0.18, height: s * 0.9)
            ctx.fill(Path(roundedRect: plank, cornerRadius: s * 0.03), with: .color(Theme.wood))
        }
        if showPier {
            // 小包の木箱
            let crate = CGRect(x: r.midX - s * 0.2, y: r.midY - s * 0.2, width: s * 0.4, height: s * 0.34)
            ctx.fill(Path(roundedRect: crate.offsetBy(dx: s * 0.04, dy: s * 0.05), cornerRadius: s * 0.04), with: .color(Theme.seaFar.opacity(0.2)))
            ctx.fill(Path(roundedRect: crate, cornerRadius: s * 0.04), with: .color(Theme.parcel))
            var x = Path()
            x.move(to: CGPoint(x: crate.minX, y: crate.midY)); x.addLine(to: CGPoint(x: crate.maxX, y: crate.midY))
            x.move(to: CGPoint(x: crate.midX, y: crate.minY)); x.addLine(to: CGPoint(x: crate.midX, y: crate.maxY))
            ctx.stroke(x, with: .color(Theme.paper.opacity(0.8)), lineWidth: max(1, s * 0.05))
        }
    }

    func drawBridge(_ ctx: inout GraphicsContext, _ cell: Cell, open: Bool) {
        let r = viewport.rect(cell, in: size)
        let vertical = World.ground(Cell(cell.r - 1, cell.c)).isLand || { if case .bridge = World.ground(Cell(cell.r - 1, cell.c)) { return true }; return false }()
            || World.ground(Cell(cell.r + 1, cell.c)).isLand
        let deck = vertical ? r.insetBy(dx: s * 0.22, dy: -1) : r.insetBy(dx: -1, dy: s * 0.22)
        if open {
            ctx.fill(Path(deck.offsetBy(dx: 0, dy: s * 0.06)), with: .color(Theme.seaFar.opacity(0.25)))
            ctx.fill(Path(deck), with: .color(Theme.wood))
            for i in 0..<4 {
                let t = CGFloat(i) / 4
                var line = Path()
                if vertical {
                    line.move(to: CGPoint(x: deck.minX, y: r.minY + s * t)); line.addLine(to: CGPoint(x: deck.maxX, y: r.minY + s * t))
                } else {
                    line.move(to: CGPoint(x: r.minX + s * t, y: deck.minY)); line.addLine(to: CGPoint(x: r.minX + s * t, y: deck.maxY))
                }
                ctx.stroke(line, with: .color(Theme.trunk.opacity(0.6)), lineWidth: max(0.5, s * 0.03))
            }
        } else {
            // 杭だけ（まだかかっていない）
            ctx.stroke(Path(deck), with: .color(Theme.foam.opacity(0.7)), style: StrokeStyle(lineWidth: max(1, s * 0.05), dash: [s * 0.12, s * 0.1]))
        }
    }

    func lighthouse(_ ctx: inout GraphicsContext, _ r: CGRect) {
        shadow(&ctx, r, scale: 0.6)
        var tower = Path()
        tower.move(to: CGPoint(x: r.midX - s * 0.18, y: r.maxY - s * 0.15))
        tower.addLine(to: CGPoint(x: r.midX - s * 0.1, y: r.minY + s * 0.2))
        tower.addLine(to: CGPoint(x: r.midX + s * 0.1, y: r.minY + s * 0.2))
        tower.addLine(to: CGPoint(x: r.midX + s * 0.18, y: r.maxY - s * 0.15))
        tower.closeSubpath()
        ctx.fill(tower, with: .color(Theme.wall))
        ctx.fill(Path(CGRect(x: r.midX - s * 0.15, y: r.midY, width: s * 0.3, height: s * 0.1)), with: .color(Theme.post))
        ctx.fill(Path(CGRect(x: r.midX - s * 0.12, y: r.minY + s * 0.3, width: s * 0.24, height: s * 0.08)), with: .color(Theme.post))
        ctx.fill(Path(ellipseIn: CGRect(x: r.midX - s * 0.11, y: r.minY + s * 0.04, width: s * 0.22, height: s * 0.2)), with: .color(Theme.sun))
    }

    func field(_ ctx: inout GraphicsContext, _ r: CGRect) {
        let f = r.insetBy(dx: s * 0.08, dy: s * 0.08)
        ctx.fill(Path(roundedRect: f, cornerRadius: s * 0.1), with: .color(Color(hex: 0xB98A5A)))
        for i in 0..<3 {
            let y = f.minY + f.height * (0.2 + 0.3 * CGFloat(i))
            for j in 0..<3 {
                let x = f.minX + f.width * (0.2 + 0.3 * CGFloat(j))
                ctx.fill(Path(ellipseIn: CGRect(x: x - s * 0.07, y: y - s * 0.07, width: s * 0.14, height: s * 0.14)), with: .color(Theme.leaf))
            }
        }
    }

    func hut(_ ctx: inout GraphicsContext, _ r: CGRect) {
        shadow(&ctx, r, scale: 0.8)
        let body = CGRect(x: r.minX + s * 0.15, y: r.midY - s * 0.05, width: s * 0.7, height: s * 0.38)
        ctx.fill(Path(roundedRect: body, cornerRadius: s * 0.04), with: .color(Theme.wood))
        var roof = Path()
        roof.move(to: CGPoint(x: body.minX - s * 0.06, y: body.minY + s * 0.02))
        roof.addLine(to: CGPoint(x: r.midX, y: r.minY + s * 0.12))
        roof.addLine(to: CGPoint(x: body.maxX + s * 0.06, y: body.minY + s * 0.02))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(Theme.sea))
    }

    func fallenTree(_ ctx: inout GraphicsContext, _ r: CGRect) {
        var log = Path()
        log.move(to: CGPoint(x: r.minX + s * 0.12, y: r.maxY - s * 0.25))
        log.addLine(to: CGPoint(x: r.maxX - s * 0.15, y: r.minY + s * 0.3))
        ctx.stroke(log, with: .color(Theme.trunk), style: StrokeStyle(lineWidth: s * 0.16, lineCap: .round))
        for k in 0..<3 {
            let c = CGPoint(x: r.maxX - s * (0.2 + 0.08 * CGFloat(k)), y: r.minY + s * (0.25 + 0.06 * CGFloat(k)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s * 0.13, y: c.y - s * 0.1, width: s * 0.26, height: s * 0.2)), with: .color(k % 2 == 0 ? Theme.leaf : Theme.leafDeep))
        }
    }
}

/// 封筒と箱の小さな絵
enum MailGlyph {
    static func draw(_ ctx: inout GraphicsContext, kind: MailKind, in r: CGRect) {
        switch kind {
        case .letter, .express:
            let env = Path(roundedRect: r, cornerRadius: r.height * 0.15)
            ctx.fill(env, with: .color(kind == .express ? Theme.express : Theme.letter))
            var flap = Path()
            flap.move(to: CGPoint(x: r.minX, y: r.minY)); flap.addLine(to: CGPoint(x: r.midX, y: r.midY + r.height * 0.05)); flap.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            ctx.stroke(flap, with: .color(.white), style: StrokeStyle(lineWidth: max(1, r.height * 0.14), lineCap: .round, lineJoin: .round))
        case .parcel:
            ctx.fill(Path(roundedRect: r, cornerRadius: r.height * 0.12), with: .color(Theme.parcel))
            var tape = Path()
            tape.move(to: CGPoint(x: r.midX, y: r.minY)); tape.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            ctx.stroke(tape, with: .color(Theme.paper), lineWidth: max(1, r.width * 0.16))
        }
    }
}

/// 封筒の絵（SwiftUI の部品として）
struct MailIcon: View {
    var kind: MailKind
    var size: CGFloat = 18
    var body: some View {
        Canvas { ctx, sz in
            MailGlyph.draw(&ctx, kind: kind, in: CGRect(origin: .zero, size: sz).insetBy(dx: 1, dy: sz.height * 0.15))
        }
        .frame(width: size, height: size * 0.8)
        .accessibilityHidden(true)
    }
}

/// 道順（赤い破線）と、歩いたあと（足あと）
struct RouteLayer: View {
    var viewport: Viewport
    var route: [Cell]
    /// 歩き終えたマスの数（出発の前は 0）
    var walked: Int
    /// 家に着く予定の時刻（家のマス → ラベルと遅れ）
    var bubbles: [(Cell, String, Bool)]

    var body: some View {
        Canvas { ctx, size in
            let s = viewport.tile(in: size)
            guard route.count >= 2 else {
                // 郵便局の上の「ここから」
                let c = viewport.center(World.office, in: size)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - s * 0.6, y: c.y - s * 0.6, width: s * 1.2, height: s * 1.2)),
                           with: .color(Theme.post.opacity(0.8)), style: StrokeStyle(lineWidth: max(1.5, s * 0.07), dash: [s * 0.16, s * 0.1]))
                return
            }
            let pts = route.map { viewport.center($0, in: size) }
            var line = Path()
            line.addLines(pts)
            // 白い縁 → 赤い破線
            ctx.stroke(line, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: s * 0.26, lineCap: .round, lineJoin: .round))
            ctx.stroke(line, with: .color(Theme.post), style: StrokeStyle(lineWidth: s * 0.13, lineCap: .round, lineJoin: .round, dash: [s * 0.22, s * 0.16]))
            // 歩いたところは足あと
            if walked > 0 {
                for i in 1...min(walked, pts.count - 1) {
                    let a = pts[i - 1], b = pts[i]
                    let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                    let side: CGFloat = i % 2 == 0 ? 1 : -1
                    let dx = b.x - a.x, dy = b.y - a.y
                    let len = max(1, hypot(dx, dy))
                    let nx = -dy / len * s * 0.08 * side, ny = dx / len * s * 0.08 * side
                    let foot = CGRect(x: mid.x + nx - s * 0.06, y: mid.y + ny - s * 0.08, width: s * 0.12, height: s * 0.16)
                    ctx.fill(Path(ellipseIn: foot), with: .color(Theme.postDeep.opacity(0.85)))
                }
            }
            // 向きの矢印（4 マスごと）
            for i in stride(from: 2, to: pts.count, by: 4) {
                let a = pts[i - 1], b = pts[i]
                let ang = atan2(b.y - a.y, b.x - a.x)
                var arrow = Path()
                let tip = CGPoint(x: (a.x + b.x) / 2 + cos(ang) * s * 0.12, y: (a.y + b.y) / 2 + sin(ang) * s * 0.12)
                arrow.move(to: CGPoint(x: tip.x - cos(ang - 0.6) * s * 0.18, y: tip.y - sin(ang - 0.6) * s * 0.18))
                arrow.addLine(to: tip)
                arrow.addLine(to: CGPoint(x: tip.x - cos(ang + 0.6) * s * 0.18, y: tip.y - sin(ang + 0.6) * s * 0.18))
                ctx.stroke(arrow, with: .color(Theme.postDeep), style: StrokeStyle(lineWidth: max(1.2, s * 0.06), lineCap: .round, lineJoin: .round))
            }
            // 終わりの点
            if let end = pts.last {
                ctx.fill(Path(ellipseIn: CGRect(x: end.x - s * 0.17, y: end.y - s * 0.17, width: s * 0.34, height: s * 0.34)), with: .color(Theme.post))
                ctx.fill(Path(ellipseIn: CGRect(x: end.x - s * 0.08, y: end.y - s * 0.08, width: s * 0.16, height: s * 0.16)), with: .color(.white))
            }
            // 着く時刻の吹き出し
            for (cell, text, late) in bubbles where viewport.contains(cell) {
                let c = viewport.center(cell, in: size)
                let label = ctx.resolve(Text(text).font(.system(size: max(8, s * 0.34), weight: .heavy, design: .rounded)).foregroundColor(late ? .white : Theme.ink))
                let sz = label.measure(in: CGSize(width: 200, height: 50))
                let pill = CGRect(x: c.x - sz.width / 2 - 4, y: c.y + s * 0.34, width: sz.width + 8, height: sz.height + 2)
                ctx.fill(Path(roundedRect: pill.offsetBy(dx: 0, dy: 1.5), cornerRadius: pill.height / 2), with: .color(Theme.seaFar.opacity(0.25)))
                ctx.fill(Path(roundedRect: pill, cornerRadius: pill.height / 2), with: .color(late ? Theme.post : .white))
                ctx.draw(label, at: CGPoint(x: pill.midX, y: pill.midY))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 郵便屋さん（赤い帽子の小さな人。道具で乗り物が変わる）
struct PostmanFigure: View {
    var tool: Tool
    var outfit: Color
    var size: CGFloat
    var bob: CGFloat = 0

    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width
            let c = CGPoint(x: s / 2, y: s / 2 + bob)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s * 0.3, y: s * 0.78, width: s * 0.6, height: s * 0.16)), with: .color(Theme.seaFar.opacity(0.25)))
            switch tool {
            case .bike:
                for dx in [-0.22, 0.22] {
                    let w = CGRect(x: c.x + s * dx - s * 0.15, y: c.y + s * 0.12, width: s * 0.3, height: s * 0.3)
                    ctx.stroke(Path(ellipseIn: w), with: .color(Theme.ink), lineWidth: s * 0.06)
                }
                var frame = Path()
                frame.move(to: CGPoint(x: c.x - s * 0.22, y: c.y + s * 0.27)); frame.addLine(to: CGPoint(x: c.x, y: c.y + s * 0.1)); frame.addLine(to: CGPoint(x: c.x + s * 0.22, y: c.y + s * 0.27))
                ctx.stroke(frame, with: .color(Theme.post), lineWidth: s * 0.06)
            case .boat:
                var hull = Path()
                hull.move(to: CGPoint(x: c.x - s * 0.42, y: c.y + s * 0.1))
                hull.addQuadCurve(to: CGPoint(x: c.x + s * 0.42, y: c.y + s * 0.1), control: CGPoint(x: c.x, y: c.y + s * 0.55))
                hull.closeSubpath()
                ctx.fill(hull, with: .color(Theme.wood))
                ctx.stroke(hull, with: .color(Theme.trunk), lineWidth: s * 0.04)
            case .walk:
                break
            }
            // からだ
            ctx.fill(Path(roundedRect: CGRect(x: c.x - s * 0.17, y: c.y - s * 0.08, width: s * 0.34, height: s * 0.32), cornerRadius: s * 0.12), with: .color(outfit))
            // かばん
            ctx.fill(Path(roundedRect: CGRect(x: c.x + s * 0.08, y: c.y + s * 0.02, width: s * 0.18, height: s * 0.16), cornerRadius: s * 0.04), with: .color(Theme.parcel))
            // 顔と帽子
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - s * 0.16, y: c.y - s * 0.4, width: s * 0.32, height: s * 0.32)), with: .color(Color(hex: 0xF5CDA7)))
            var cap = Path()
            cap.addArc(center: CGPoint(x: c.x, y: c.y - s * 0.27), radius: s * 0.17, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            cap.closeSubpath()
            ctx.fill(cap, with: .color(Theme.post))
            ctx.fill(Path(roundedRect: CGRect(x: c.x - s * 0.05, y: c.y - s * 0.3, width: s * 0.28, height: s * 0.06), cornerRadius: s * 0.03), with: .color(Theme.postDeep))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
