import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: Sheet
    var body: some View {
        switch sheet {
        case .result: ResultSheet()
        case .residents: ResidentsSheet()
        case .gifts: GiftsSheet()
        case .days: DaysSheet()
        case .settings: SettingsSheet()
        case .paywall: PaywallSheet()
        }
    }
}

/// シートの共通の枠（白砂の地・上に見出し・下に閉じる）
struct SheetFrame<Content: View, Footer: View>: View {
    var title: String
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(Theme.title(22)).foregroundStyle(.white)
                .shadow(color: Theme.seaFar.opacity(0.35), radius: 0, x: 0, y: 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.gapL).padding(.top, Theme.gapL).padding(.bottom, 26)
                .background(alignment: .bottom) {
                    // 上は海、波打ち際の泡を越えて砂浜になる
                    ZStack(alignment: .bottom) {
                        LinearGradient(colors: [Theme.sea, Theme.seaLight], startPoint: .top, endPoint: .bottom)
                        WaveEdge().fill(Theme.foam).frame(height: 22).offset(y: 4)
                        WaveEdge().fill(Theme.sand).frame(height: 18).offset(y: 6)
                    }
                    .allowsHitTesting(false)
                }
            ScrollView { content.padding(.horizontal, Theme.gapL).padding(.bottom, Theme.gapL) }
        }
        .safeAreaInset(edge: .bottom) {
            footer.padding(.horizontal, Theme.gapL).padding(.vertical, Theme.gapS)
                .background(Theme.sand.opacity(0.96))
        }
        .background(Theme.sand.ignoresSafeArea())
    }
}

/// 波打ち際の形（上がゆるい波）
struct WaveEdge: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.midY))
        let n = 6
        let w = r.width / CGFloat(n)
        for i in 0..<n {
            let x0 = r.minX + CGFloat(i) * w
            p.addQuadCurve(to: CGPoint(x: x0 + w / 2, y: r.midY), control: CGPoint(x: x0 + w / 4, y: r.minY))
            p.addQuadCurve(to: CGPoint(x: x0 + w, y: r.midY), control: CGPoint(x: x0 + w * 3 / 4, y: r.maxY))
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct CloseButton: View {
    @Environment(AppModel.self) private var model
    var title: String = tr("閉じる", "Close")
    var body: some View {
        Button(title) { model.activeSheet = nil }
            .buttonStyle(ToyButtonStyle.white)
            .accessibilityIdentifier("main.close")
    }
}

// MARK: - 結果

struct ResultSheet: View {
    @Environment(AppModel.self) private var model
    @State private var shown = false

    var body: some View {
        if let r = model.result {
            SheetFrame(title: r.perfect ? tr("全部とどいた！", "All delivered!") : tr("今日の配達", "Today's round")) {
                VStack(spacing: Theme.gapM) {
                    // 星（スタンプがぽんと押される）
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < r.stars ? "star.fill" : "star")
                                .font(.system(size: 40, weight: .heavy))
                                .foregroundStyle(i < r.stars ? Theme.stamp : Theme.inkFaint.opacity(0.4))
                                .scaleEffect(shown || model.still ? 1 : 0.3)
                                .rotationEffect(.degrees(shown || model.still ? Double(i - 1) * 8 : -40))
                                .animation(.spring(response: 0.4, dampingFraction: 0.55).delay(Double(i) * 0.12), value: shown)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(trf("星 %d つ", "%d stars", r.stars))
                    HStack(spacing: Theme.gapM) {
                        stat(tr("届けた", "Delivered"), "\(r.delivered.count)/\(r.delivered.count + r.missed.count)")
                        stat(tr("帰った時刻", "Back at"), Clock.label(r.minutes), warn: r.minutes > r.limit)
                        stat(tr("日の入り", "Sunset"), r.limit > 9_999 ? tr("なし", "none") : Clock.label(r.limit))
                    }
                    if !r.counts {
                        Text(r.isDaily ? tr("この日の記録は最初の 1 回だけ。いまのは練習として。", "Only the first run of a day counts. This one was practice.")
                             : tr("練習は、日暮れまでに全部届けると仲良し度が入る。", "Practice earns friendship only for a perfect round."))
                            .font(Theme.small(12)).foregroundStyle(Theme.inkSoft).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if r.counts && r.isDaily && r.streak > 0 {
                        HStack { StreakStamp(days: r.streak); Text(tr("つづけて配達中", "days in a row")).font(Theme.head(14)).foregroundStyle(Theme.ink); Spacer() }
                    }
                    ForEach(r.newBridges, id: \.self) { islet in
                        HStack(spacing: 10) {
                            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill").font(.system(size: 22)).foregroundStyle(Theme.wood)
                            Text(trf("%@ に橋がかかった！", "A bridge to %@!", Islets.name(islet))).font(Theme.head(16)).foregroundStyle(Theme.ink)
                            Spacer()
                        }
                        .padding(12).glass()
                    }
                    if !r.newGifts.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(tr("おみやげをもらった", "You got gifts")).font(Theme.head(15)).foregroundStyle(Theme.ink)
                            ForEach(r.newGifts) { g in
                                HStack(spacing: 10) {
                                    GiftArt(gift: g, size: 40)
                                    Text(g.name).font(Theme.body(15)).foregroundStyle(Theme.ink)
                                    Spacer()
                                }
                            }
                        }
                        .padding(12).glass()
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(r.delivered, id: \.self) { m in
                            let res = Residents.get(m.resident)
                            HStack(alignment: .top, spacing: 10) {
                                ResidentBadge(resident: res, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(res.name).font(Theme.head(14)).foregroundStyle(Theme.ink)
                                        if let g = r.gained[m.resident] { Text("+\(g) ♥").font(Theme.small(12)).foregroundStyle(Theme.heart) }
                                    }
                                    Text(trf("「%@」", "“%@”", res.line(Int(model.puzzle.seed % 3) + m.resident))).font(Theme.body(13)).foregroundStyle(Theme.inkSoft)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                        ForEach(r.missed, id: \.self) { m in
                            let res = Residents.get(m.resident)
                            HStack(spacing: 10) {
                                ResidentBadge(resident: res, size: 36).opacity(0.5)
                                Text(trf("%@ には届かなかった", "Couldn't reach %@", res.name)).font(Theme.body(13)).foregroundStyle(Theme.post)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(12).glass()
                    if !r.perfect {
                        Text(tip(r)).font(Theme.body(13)).foregroundStyle(Theme.ink)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.stamp.opacity(0.25)))
                    }
                }
            } footer: {
                HStack(spacing: 8) {
                    ShareLink(item: shareText(r)) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 17, weight: .bold))
                    }
                    .buttonStyle(ToyButtonStyle.white)
                    .frame(width: 56)
                    .accessibilityLabel(tr("結果を共有", "Share result"))
                    Button(tr("もう一度", "Try again")) { model.retry() }
                        .buttonStyle(ToyButtonStyle.white)
                        .accessibilityIdentifier("main.retry")
                    Button(tr("島へ戻る", "Back to island")) { model.resultClosed() }
                        .buttonStyle(ToyButtonStyle())
                        .accessibilityIdentifier("main.close")
                }
            }
            .onAppear { shown = true }
        }
    }

    func stat(_ title: String, _ value: String, warn: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(title).font(Theme.small(11)).foregroundStyle(Theme.inkSoft)
            Text(value).font(Theme.number(20)).foregroundStyle(warn ? Theme.post : Theme.ink)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 10).glass(Theme.radiusS)
    }

    /// 答えの道順は見せず、星と届いた数と時刻だけを共有する
    func shareText(_ r: DeliveryResult) -> String {
        let stars = String(repeating: "★", count: r.stars) + String(repeating: "☆", count: 3 - r.stars)
        let bag = r.delivered.map { $0.kind == .parcel ? "📦" : ($0.kind == .express ? "📮" : "✉️") }.joined() + String(repeating: "▫️", count: r.missed.count)
        let day = (r.day ?? model.today).replacingOccurrences(of: "-", with: "/")
        return trf("しまの郵便屋さん %@\n%@ %d/%d通・%@ 帰着（日の入り %@）\n%@", "Island Post %@\n%@ %d/%d delivered · back %@ (sunset %@)\n%@",
                   day, stars, r.delivered.count, r.delivered.count + r.missed.count, Clock.label(r.minutes), r.limit > 9_999 ? "-" : Clock.label(r.limit), bag)
    }

    func tip(_ r: DeliveryResult) -> String {
        if r.missed.contains(where: { $0.kind == .express }) { return tr("ヒント：速達は 12:00 まで。先に回すと留守にならない。", "Tip: express must arrive by 12:00 — visit those first.") }
        if r.minutes > r.limit { return tr("ヒント：小包は重い。船着き場で受け取るのを後にすると速い。坂は徒歩、平地は自転車、浅瀬は小舟。", "Tip: parcels are heavy — pick them up later. Walk on hills, bike on flat, boat over shallows.") }
        return tr("ヒント：道順の吹き出しの時刻を見ながら、順番を入れかえてみよう。", "Tip: watch the arrival times on the map and try another order.")
    }
}

/// 住人の家のしるし（屋根の色の家）
struct ResidentBadge: View {
    var resident: Resident
    var size: CGFloat = 40
    var locked = false
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width
            ctx.fill(Path(ellipseIn: CGRect(origin: .zero, size: sz)), with: .color(locked ? Theme.glassLine : Theme.shallow.opacity(0.6)))
            let body = CGRect(x: s * 0.26, y: s * 0.45, width: s * 0.48, height: s * 0.32)
            ctx.fill(Path(roundedRect: body, cornerRadius: s * 0.04), with: .color(locked ? Theme.inkFaint.opacity(0.4) : Theme.wall))
            var roof = Path()
            roof.move(to: CGPoint(x: s * 0.18, y: s * 0.48)); roof.addLine(to: CGPoint(x: s * 0.5, y: s * 0.2)); roof.addLine(to: CGPoint(x: s * 0.82, y: s * 0.48)); roof.closeSubpath()
            ctx.fill(roof, with: .color(locked ? Theme.inkFaint.opacity(0.5) : Color(hex: resident.roof)))
            ctx.fill(Path(roundedRect: CGRect(x: s * 0.44, y: s * 0.6, width: s * 0.12, height: s * 0.17), cornerRadius: 2), with: .color(locked ? .clear : Color(hex: resident.roof).opacity(0.7)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 住人

struct ResidentsSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let open = model.openIslets
        SheetFrame(title: tr("島の住人", "Islanders")) {
            VStack(spacing: Theme.gapM) {
                Text(trf("仲良し度の合計 %d ♥", "Total friendship %d ♥", model.save.totalFriendship)).font(Theme.head(15)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(0...8, id: \.self) { islet in
                    let people = Residents.all.filter { $0.islet == islet }
                    let isOpen = islet == 0 || open.contains(islet)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(Islets.name(islet)).font(Theme.head(15)).foregroundStyle(Theme.ink)
                            Spacer()
                            if !isOpen {
                                Text(World.freeIslets.contains(islet) ? trf("%d ♥ で橋", "Bridge at %d ♥", World.bridgeCost(islet)) : trf("Pro・%d ♥ で橋", "Pro · bridge at %d ♥", World.bridgeCost(islet)))
                                    .font(Theme.small(11)).foregroundStyle(Theme.inkSoft)
                            }
                        }
                        ForEach(people) { r in
                            let pts = model.save.friendship[r.id, default: 0]
                            HStack(spacing: 10) {
                                ResidentBadge(resident: r, size: 40, locked: !isOpen)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(isOpen ? r.name : "？？？").font(Theme.head(14)).foregroundStyle(Theme.ink)
                                    Text(isOpen ? r.role : tr("橋がかかると会える", "Meet them once bridged")).font(Theme.small(12)).foregroundStyle(Theme.inkSoft)
                                }
                                Spacer()
                                if isOpen {
                                    HStack(spacing: 2) {
                                        ForEach(0..<3, id: \.self) { i in
                                            Image(systemName: i < Scoring.level(pts) ? "heart.fill" : "heart").font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(i < Scoring.level(pts) ? Theme.heart : Theme.inkFaint.opacity(0.5))
                                        }
                                    }
                                    .accessibilityLabel(trf("仲良し度 %d", "Friendship %d", pts))
                                }
                            }
                        }
                    }
                    .padding(12).glass()
                }
            }
        } footer: { CloseButton() }
    }
}

// MARK: - おみやげ

struct GiftsSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        let got = model.save.gifts
        SheetFrame(title: trf("おみやげ図鑑 %d/72", "Gift book %d/72", got.count)) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 12) {
                ForEach(Residents.allGifts) { g in
                    let have = got.contains(g.id)
                    VStack(spacing: 4) {
                        GiftArt(gift: g, size: 48).opacity(have ? 1 : 0.18).saturation(have ? 1 : 0)
                        Text(have ? g.name : "？").font(Theme.small(10)).foregroundStyle(Theme.ink).lineLimit(2).multilineTextAlignment(.center)
                            .frame(height: 26)
                    }
                    .padding(6)
                    .frame(maxWidth: .infinity)
                    .glass(Theme.radiusS)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(have ? g.name : tr("まだ", "Not yet"))
                }
            }
            Text(tr("住人と仲良くなると、おみやげをくれる（1 人 3 つ）。", "Islanders give gifts as you become friends (3 each)."))
                .font(Theme.small(12)).foregroundStyle(Theme.inkSoft).padding(.top, Theme.gapM)
        } footer: { CloseButton() }
    }
}

/// おみやげの絵（種類で形が変わる）
struct GiftArt: View {
    var gift: Gift
    var size: CGFloat = 44
    var body: some View {
        Canvas { ctx, sz in
            let s = sz.width, c = CGPoint(x: s / 2, y: s / 2)
            let col = Color(hex: gift.color)
            ctx.fill(Path(ellipseIn: CGRect(origin: .zero, size: sz)), with: .color(Theme.paper))
            switch gift.kind {
            case .flower:
                for i in 0..<5 {
                    let a = Double(i) / 5 * 2 * .pi
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x + cos(a) * s * 0.18 - s * 0.14, y: c.y + sin(a) * s * 0.18 - s * 0.14, width: s * 0.28, height: s * 0.28)), with: .color(col))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - s * 0.09, y: c.y - s * 0.09, width: s * 0.18, height: s * 0.18)), with: .color(Theme.sun))
            case .shell:
                var p = Path()
                p.move(to: CGPoint(x: c.x, y: s * 0.78))
                p.addCurve(to: CGPoint(x: c.x, y: s * 0.2), control1: CGPoint(x: s * 0.05, y: s * 0.7), control2: CGPoint(x: s * 0.2, y: s * 0.2))
                p.addCurve(to: CGPoint(x: c.x, y: s * 0.78), control1: CGPoint(x: s * 0.8, y: s * 0.2), control2: CGPoint(x: s * 0.95, y: s * 0.7))
                ctx.fill(p, with: .color(col))
                for k in [-0.15, 0.0, 0.15] {
                    var l = Path(); l.move(to: CGPoint(x: c.x, y: s * 0.76)); l.addLine(to: CGPoint(x: c.x + s * k, y: s * 0.3))
                    ctx.stroke(l, with: .color(.white.opacity(0.7)), lineWidth: 1.5)
                }
            case .fish:
                ctx.fill(Path(ellipseIn: CGRect(x: s * 0.18, y: s * 0.34, width: s * 0.5, height: s * 0.32)), with: .color(col))
                var tail = Path(); tail.move(to: CGPoint(x: s * 0.64, y: c.y)); tail.addLine(to: CGPoint(x: s * 0.84, y: s * 0.34)); tail.addLine(to: CGPoint(x: s * 0.84, y: s * 0.66)); tail.closeSubpath()
                ctx.fill(tail, with: .color(col))
                ctx.fill(Path(ellipseIn: CGRect(x: s * 0.27, y: s * 0.44, width: s * 0.07, height: s * 0.07)), with: .color(Theme.ink))
            case .fruit:
                ctx.fill(Path(ellipseIn: CGRect(x: s * 0.22, y: s * 0.28, width: s * 0.56, height: s * 0.52)), with: .color(col))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x, y: s * 0.16, width: s * 0.2, height: s * 0.12)), with: .color(Theme.leaf))
            case .bread:
                ctx.fill(Path(roundedRect: CGRect(x: s * 0.18, y: s * 0.32, width: s * 0.64, height: s * 0.38), cornerRadius: s * 0.18), with: .color(col))
                for k in 0..<3 {
                    var l = Path(); let x = s * (0.34 + 0.14 * CGFloat(k))
                    l.move(to: CGPoint(x: x - s * 0.05, y: s * 0.4)); l.addLine(to: CGPoint(x: x + s * 0.05, y: s * 0.58))
                    ctx.stroke(l, with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            case .tool:
                var h = Path(); h.move(to: CGPoint(x: s * 0.3, y: s * 0.74)); h.addLine(to: CGPoint(x: s * 0.66, y: s * 0.3))
                ctx.stroke(h, with: .color(Theme.trunk), style: StrokeStyle(lineWidth: s * 0.1, lineCap: .round))
                ctx.fill(Path(roundedRect: CGRect(x: s * 0.52, y: s * 0.18, width: s * 0.3, height: s * 0.2), cornerRadius: s * 0.05), with: .color(col))
            case .jar:
                ctx.fill(Path(roundedRect: CGRect(x: s * 0.28, y: s * 0.32, width: s * 0.44, height: s * 0.46), cornerRadius: s * 0.12), with: .color(col))
                ctx.fill(Path(roundedRect: CGRect(x: s * 0.33, y: s * 0.22, width: s * 0.34, height: s * 0.12), cornerRadius: s * 0.03), with: .color(Theme.wood))
                ctx.fill(Path(roundedRect: CGRect(x: s * 0.34, y: s * 0.46, width: s * 0.32, height: s * 0.14), cornerRadius: 2), with: .color(.white.opacity(0.8)))
            case .star:
                var p = Path()
                for i in 0..<10 {
                    let a = Double(i) / 10 * 2 * .pi - .pi / 2
                    let rr = i % 2 == 0 ? s * 0.34 : s * 0.15
                    let pt = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
                ctx.fill(p, with: .color(col))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 過去の日

struct DaysSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        SheetFrame(title: tr("過去の日", "Past days")) {
            VStack(spacing: 8) {
                Text(model.pro ? tr("過去 30 日の島で配達できる（記録はその日の最初の 1 回）。", "Play any of the last 30 days (first run counts).")
                     : tr("記録は見られる。過去の島で配達するのは Pro。", "See your records. Playing past days needs Pro."))
                    .font(Theme.small(12)).foregroundStyle(Theme.inkSoft).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(1...30, id: \.self) { back in
                    let day = Days.offset(model.now, days: -back, calendar: model.calendar)
                    let rec = model.save.days[day]
                    Button { model.startPast(day) } label: {
                        HStack {
                            Text(day.replacingOccurrences(of: "-", with: "/")).font(Theme.number(15)).foregroundStyle(Theme.ink)
                            Spacer()
                            if let rec {
                                StarRow(stars: rec.stars, size: 14)
                                Text("\(rec.delivered)/\(rec.total)").font(Theme.small(12)).foregroundStyle(Theme.inkSoft)
                            } else {
                                Text(tr("未配達", "Not played")).font(Theme.small(12)).foregroundStyle(Theme.inkFaint)
                            }
                            Image(systemName: model.pro ? "chevron.right" : "lock.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.inkFaint)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .glass(Theme.radiusS)
                    }
                    .buttonStyle(.plain)
                }
            }
        } footer: { CloseButton() }
    }
}

// MARK: - 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        @Bindable var model = model
        SheetFrame(title: tr("設定", "Settings")) {
            VStack(spacing: Theme.gapM) {
                VStack(spacing: 0) {
                    Toggle(tr("効果音", "Sound effects"), isOn: $model.soundOn).padding(12)
                    Divider()
                    Toggle(tr("振動", "Haptics"), isOn: $model.hapticsOn).padding(12)
                    Divider()
                    Toggle(isOn: Binding(get: { model.relaxed }, set: { v in if model.pro { model.relaxed = v } else { model.activeSheet = .paywall } })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("のんびりモード（練習）", "Relaxed mode (practice)"))
                            Text(tr("日暮れなしで道順を考える・Pro", "No sunset, just routes · Pro")).font(Theme.small(11)).foregroundStyle(Theme.inkSoft)
                        }
                    }.padding(12)
                }
                .font(Theme.body(15)).foregroundStyle(Theme.ink).tint(Theme.post)
                .glass()
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("郵便屋さんの服", "Postie's outfit")).font(Theme.head(15)).foregroundStyle(Theme.ink)
                    HStack(spacing: 10) {
                        ForEach(AppModel.outfits.indices, id: \.self) { i in
                            Button {
                                if i == 0 || model.pro { model.save.outfit = i; model.persist() } else { model.activeSheet = .paywall }
                            } label: {
                                PostmanFigure(tool: .walk, outfit: AppModel.outfits[i], size: 44)
                                    .background(Circle().fill(model.save.outfit == i ? Theme.stamp.opacity(0.4) : .white))
                                    .overlay(alignment: .bottomTrailing) {
                                        if i > 0 && !model.pro { Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Theme.inkSoft) }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(trf("服 %d", "Outfit %d", i + 1))
                        }
                    }
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading).glass()
                VStack(spacing: 8) {
                    Button(model.pro ? tr("Pro（購入済み）", "Pro (owned)") : tr("Pro を見る", "See Pro")) { model.activeSheet = .paywall }
                        .buttonStyle(ToyButtonStyle(fill: Theme.stamp, edge: Color(hex: 0xC98B1C), text: Theme.ink, height: 48))
                        .accessibilityIdentifier("main.pro")
                    Button(tr("購入を復元", "Restore purchases")) { Task { await model.purchases.restore(); model.syncPro() } }
                        .buttonStyle(ToyButtonStyle.white)
                    Button(tr("遊び方をもう一度見る", "Show the tutorial again")) {
                        model.activeSheet = nil
                        model.onboardingPage = 0
                        model.onboarded = false
                    }
                    .buttonStyle(ToyButtonStyle.white)
                }
                Text(tr("記録と仲良し度は、この端末の中だけに保存します。外に送ったり集めたりはしません。", "Your records stay on this device only. Nothing is sent or collected."))
                    .font(Theme.small(12)).foregroundStyle(Theme.inkSoft).frame(maxWidth: .infinity, alignment: .leading)
            }
        } footer: { CloseButton() }
    }
}

// MARK: - Pro

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model
    @State private var message: String?

    var body: some View {
        SheetFrame(title: tr("しまの郵便屋さん Pro", "Island Post Pro")) {
            VStack(spacing: Theme.gapM) {
                Text(tr("島がもっと広がる。1 回買えばずっと。", "A bigger island, forever. One purchase."))
                    .font(Theme.body(15)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                feature("point.topleft.down.to.point.bottomright.curvepath.fill", tr("小島が 3 → 8 つに", "Islets: 3 → 8"), tr("森・貝・果樹・星見・花の小島に橋がかかり、配達がもっと広く難しくなる", "Grove, Shell, Orchard, Stargazer and Blossom islets — wider, trickier rounds"))
                feature("person.2.fill", tr("住人が 12 → 24 人に", "Islanders: 12 → 24"), tr("新しい住人の一言と、おみやげ 36 個", "New friends, their stories and 36 more gifts"))
                feature("calendar", tr("過去 30 日の島", "The last 30 days"), tr("見逃した日の島で配達できる", "Play the days you missed"))
                feature("leaf.fill", tr("のんびりモード", "Relaxed mode"), tr("練習で日暮れなし。道順だけをじっくり", "Practice without a sunset"))
                feature("tshirt.fill", tr("郵便屋さんの服 4 色", "4 outfits"), tr("緑・橙・紫・紺", "Green, orange, purple, navy"))
                if model.canTrial {
                    Button(tr("Pro の小島を 1 回おためし（今日だけ）", "Try a Pro islet once (today)")) { model.startTrial() }
                        .buttonStyle(ToyButtonStyle.white)
                        .accessibilityIdentifier("main.trial")
                }
                if let message { Text(message).font(Theme.small(12)).foregroundStyle(Theme.post) }
            }
        } footer: {
            VStack(spacing: 8) {
                if model.pro {
                    Text(tr("Pro は購入済みです。ありがとう！", "You own Pro. Thank you!")).font(Theme.head(15)).foregroundStyle(Theme.ink)
                } else if let product = model.purchases.products.first {
                    Button(trf("%@ で Pro にする（買い切り）", "Get Pro for %@ (one-time)", product.displayPrice)) {
                        Task {
                            let out = await model.purchases.purchase(product)
                            model.syncPro()
                            if out == .failed { message = tr("購入できませんでした。時間をおいて試してね。", "Purchase failed. Please try again later.") }
                            if model.pro { model.activeSheet = nil }
                        }
                    }
                    .buttonStyle(ToyButtonStyle())
                    .accessibilityIdentifier("main.buy")
                } else {
                    Text(model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…") : tr("いまは購入できません。通信を確かめて、あとで開き直してね。", "Purchases aren't available right now. Check your connection and try later."))
                        .font(Theme.small(13)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                }
                HStack(spacing: 8) {
                    Button(tr("購入を復元", "Restore purchases")) { Task { await model.purchases.restore(); model.syncPro() } }
                        .buttonStyle(ToyButtonStyle.white)
                    CloseButton()
                }
            }
        }
    }

    func feature(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                .frame(width: 38, height: 38).background(RoundedRectangle(cornerRadius: 10).fill(Theme.sea))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.head(15)).foregroundStyle(Theme.ink)
                Text(detail).font(Theme.small(12)).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(12).glass()
    }
}
