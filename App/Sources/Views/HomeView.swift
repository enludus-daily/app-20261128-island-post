import SwiftUI

/// ホーム：島と今日の郵便、次の橋まで、遊び方の入口
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.seaLight, Theme.sea], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            GeometryReader { geo in
                // 2 列は広い画面（幅 600pt 以上）だけ。狭いときは縦に並べる
                if sizeClass == .regular && geo.size.width >= 600 {
                    HStack(spacing: Theme.gapL) {
                        VStack(spacing: Theme.gapM) {
                            HomeHeader()
                            IslandCard()
                        }
                        VStack(spacing: Theme.gapM) {
                            TodayCard()
                            BridgeCard()
                            HomeMenu()
                            Spacer(minLength: 0)
                            DailyButton()
                        }
                        .frame(width: min(360, geo.size.width * 0.42))
                    }
                    .padding(Theme.gapL)
                } else {
                    VStack(spacing: Theme.gapM) {
                        HomeHeader()
                        IslandCard()
                        TodayCard()
                        BridgeCard()
                        HomeMenu()
                    }
                    .padding(.horizontal, Theme.gapM)
                    .padding(.top, Theme.gapS)
                    .safeAreaInset(edge: .bottom) {
                        DailyButton().padding(.horizontal, Theme.gapM).padding(.bottom, Theme.gapS).padding(.top, 4)
                    }
                }
            }
        }
    }
}

struct HomeHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .center, spacing: Theme.gapS) {
            VStack(alignment: .leading, spacing: 0) {
                Text(model.now.formatted(.dateTime.month().day().weekday(.wide).locale(Lang.locale)))
                    .font(Theme.small(13)).foregroundStyle(.white.opacity(0.9))
                Text(tr("しまの郵便屋さん", "Island Post")).font(Theme.title(26)).foregroundStyle(.white)
                    .shadow(color: Theme.seaFar.opacity(0.35), radius: 0, x: 0, y: 2)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            StreakStamp(days: model.save.streak)
            Button { model.activeSheet = .settings } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 17, weight: .bold))
            }
            .buttonStyle(ToyButtonStyle(fill: .white, edge: Theme.glassLine, text: Theme.ink, height: 40))
            .frame(width: 44)
            .accessibilityLabel(tr("設定", "Settings"))
            .accessibilityIdentifier("main.settings")
        }
    }
}

/// 続けた日数の切手
struct StreakStamp: View {
    var days: Int
    var body: some View {
        VStack(spacing: -2) {
            Text("\(days)").font(Theme.number(20)).foregroundStyle(Theme.post)
            Text(tr("日つづけて", "day streak")).font(Theme.small(9)).foregroundStyle(Theme.postDeep)
        }
        .frame(width: 62, height: 44)
        .background(StampShape().fill(Theme.paper))
        .overlay(StampShape().stroke(Theme.post.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2])).padding(4))
        .rotationEffect(.degrees(-4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("%d 日つづけて配達", "%d day streak", days))
    }
}

/// 切手のぎざぎざの縁
struct StampShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: r, cornerRadius: 4)
        let n = 7
        for i in 0...n {
            let x = r.minX + r.width * CGFloat(i) / CGFloat(n)
            p.addEllipse(in: CGRect(x: x - 2.5, y: r.minY - 2.5, width: 5, height: 5))
            p.addEllipse(in: CGRect(x: x - 2.5, y: r.maxY - 2.5, width: 5, height: 5))
        }
        return p.normalized(eoFill: true)
    }
}

/// 島の絵（今日の郵便がある家に目印。次の小島は霧の中に見える）
struct IslandCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let p = model.todayPuzzle
        let open = model.openIslets
        let teaser = model.save.nextIslet(pro: model.pro)
        let vp = Viewport.around(open: open, teaser: teaser)
        GeometryReader { geo in
            let s = vp.tile(in: geo.size)
            ZStack {
                IslandBase(viewport: vp, open: open, blocked: p.blocked,
                           marks: model.playedToday ? [:] : Dictionary(uniqueKeysWithValues: p.mail.map { ($0.resident, $0.kind) }),
                           showPier: p.hasParcels && !model.playedToday)
                    .equatable()
                PostmanFigure(tool: .walk, outfit: model.outfitColor, size: s * 1.1)
                    .position(vp.center(Cell(World.office.r + 1, World.office.c), in: geo.size))
                if let teaser {
                    Text(Islets.name(teaser)).font(Theme.small(11)).foregroundStyle(Theme.inkSoft)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Capsule().fill(.white.opacity(0.85)))
                        .position(isletLabel(teaser, vp: vp, size: geo.size))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusL, style: .continuous).strokeBorder(.white.opacity(0.8), lineWidth: 3))
        .shadow(color: Theme.seaFar.opacity(0.25), radius: 0, x: 0, y: 4)
        .frame(minHeight: 220)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("島の地図。今日の郵便 %d 通", "Island map. %d items today", p.mail.count))
    }

    func isletLabel(_ islet: Int, vp: Viewport, size: CGSize) -> CGPoint {
        let cells = World.isletOf.filter { $0.value == islet }.map(\.key)
        let r = cells.map(\.r).reduce(0, +) / max(1, cells.count)
        let c = cells.map(\.c).reduce(0, +) / max(1, cells.count)
        return vp.center(Cell(r, c), in: size)
    }
}

/// 今日の郵便
struct TodayCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let p = model.todayPuzzle
        let record = model.save.days[model.today]
        HStack(spacing: Theme.gapM) {
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("今日の郵便", "Today's mail")).font(Theme.head(16)).foregroundStyle(Theme.ink)
                HStack(spacing: 10) {
                    ForEach(MailKind.allCases, id: \.self) { kind in
                        let n = p.mail.filter { $0.kind == kind }.count
                        if n > 0 {
                            HStack(spacing: 3) {
                                MailIcon(kind: kind, size: 16)
                                Text("\(n)").font(Theme.number(15)).foregroundStyle(Theme.ink)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(kindName(kind) + " \(n)")
                        }
                    }
                }
                Text(trf("日の入り %@", "Sunset %@", p.sunsetLabel)).font(Theme.small(12)).foregroundStyle(Theme.dusk)
            }
            Spacer(minLength: 0)
            if let record {
                VStack(alignment: .trailing, spacing: 2) {
                    StarRow(stars: record.stars, size: 18)
                    Text(trf("%d/%d 通・%@", "%d/%d · %@", record.delivered, record.total, Clock.label(record.minutes)))
                        .font(Theme.small(12)).foregroundStyle(Theme.inkSoft)
                }
            } else {
                Text(tr("まだ配っていない", "Not delivered yet")).font(Theme.small(13)).foregroundStyle(Theme.post)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(Theme.postSoft))
            }
        }
        .padding(14)
        .glass()
    }

    func kindName(_ k: MailKind) -> String {
        switch k {
        case .letter: tr("手紙", "Letter")
        case .express: tr("速達", "Express")
        case .parcel: tr("小包", "Parcel")
        }
    }
}

/// 次の橋まで（仲良し度の合計）
struct BridgeCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let total = model.save.totalFriendship
        let next = model.save.nextIslet(pro: model.pro)
        HStack(spacing: Theme.gapM) {
            Image(systemName: "heart.fill").font(.system(size: 20)).foregroundStyle(Theme.heart)
                .frame(width: 36, height: 36).background(Circle().fill(Theme.postSoft.opacity(0.7)))
            VStack(alignment: .leading, spacing: 4) {
                if let next {
                    let cost = World.bridgeCost(next)
                    let prev = World.bridgeCost(max(0, next - 1))
                    let needsPro = !World.freeIslets.contains(next) && !model.pro && total >= cost
                    HStack {
                        Text(trf("次の橋：%@", "Next bridge: %@", Islets.name(next))).font(Theme.head(14)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Text(needsPro ? tr("Pro でかかる", "With Pro") : trf("あと %d ♥", "%d ♥ to go", max(0, cost - total)))
                            .font(Theme.small(12)).foregroundStyle(needsPro ? Theme.post : Theme.inkSoft)
                    }
                    GeometryReader { geo in
                        let k = CGFloat(min(1, max(0, Double(total - prev) / Double(max(1, cost - prev)))))
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.glassLine)
                            Capsule().fill(Theme.heart).frame(width: max(8, geo.size.width * k))
                        }
                    }
                    .frame(height: 8)
                } else {
                    Text(tr("全部の小島に橋がかかった！", "Every islet is bridged!")).font(Theme.head(14)).foregroundStyle(Theme.ink)
                }
            }
        }
        .padding(12)
        .glass()
        .contentShape(Rectangle())
        .onTapGesture { model.activeSheet = .residents }
        .accessibilityElement(children: .combine)
    }
}

/// 遊び方の入口（同じ大きさで並べる）
struct HomeMenu: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 8) {
            item(tr("練習の島", "Practice"), "map.fill", "main.practice") { model.startPractice() }
            item(tr("住人", "Islanders"), "person.2.fill", "main.residents") { model.activeSheet = .residents }
            item(tr("おみやげ", "Gifts"), "gift.fill", "main.gifts") { model.activeSheet = .gifts }
            item(tr("過去の日", "Past days"), "calendar", "main.days") { model.activeSheet = .days }
        }
    }

    func item(_ title: String, _ icon: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.sea)
                Text(title).font(Theme.small(12)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(ToyButtonStyle(fill: .white, edge: Theme.glassLine, text: Theme.ink, height: 60))
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier(id)
    }
}

struct DailyButton: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        Button { model.startDaily() } label: {
            Label(model.playedToday ? tr("今日の島をもう一度（記録は最初の 1 回）", "Replay today (first run counts)") : tr("今日の配達へ", "Start today's round"),
                  systemImage: "envelope.fill")
        }
        .buttonStyle(ToyButtonStyle(height: 58))
        .accessibilityIdentifier("main.daily")
    }
}

struct StarRow: View {
    var stars: Int
    var size: CGFloat = 22
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star").font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < stars ? Theme.stamp : Theme.inkFaint.opacity(0.5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("星 %d つ", "%d stars", stars))
    }
}
