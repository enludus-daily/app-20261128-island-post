import SwiftUI

/// 配達の画面：島に指で道順をなぞる → 出発 → 郵便屋さんが歩く
struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ZStack {
            Theme.sea.ignoresSafeArea()
            if sizeClass == .regular {
                GeometryReader { geo in
                    // 右の列は画面の 45% まで（狭い画面で地図がつぶれないように）
                    let side = min(340, max(220, geo.size.width * 0.5))
                    HStack(spacing: Theme.gapM) {
                        MapArea().padding(.vertical, Theme.gapM)
                        VStack(spacing: Theme.gapM) {
                            PlayHeader(compact: side < 300)
                            SunBar()
                            ScrollView { MailList() }
                            ToolPicker()
                            ActionBar(compact: side < 300)
                        }
                        .frame(width: side)
                        .padding(.vertical, Theme.gapM)
                    }
                    .padding(.horizontal, Theme.gapM)
                }
            } else {
                VStack(spacing: Theme.gapS) {
                    PlayHeader().padding(.horizontal, Theme.gapM)
                    SunBar().padding(.horizontal, Theme.gapM)
                    MailStrip()
                    MapArea().padding(.horizontal, 4)
                    ToolPicker().padding(.horizontal, Theme.gapM)
                }
                .padding(.top, Theme.gapS)
                .safeAreaInset(edge: .bottom) {
                    ActionBar().padding(.horizontal, Theme.gapM).padding(.bottom, Theme.gapS).padding(.top, 4)
                }
            }
        }
    }
}

/// 上：閉じる・どの島か・ヒント
struct PlayHeader: View {
    @Environment(AppModel.self) private var model
    var compact = false

    var title: String {
        switch model.run {
        case .daily: tr("今日の郵便", "Today's mail")
        case .past(let d): trf("%@ の郵便", "Mail of %@", String(d.suffix(5)).replacingOccurrences(of: "-", with: "/"))
        case .practice: tr("練習の島", "Practice")
        case .trial: tr("Pro の小島をおためし", "Pro islet trial")
        }
    }

    var body: some View {
        HStack(spacing: Theme.gapS) {
            Button { model.quit() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .heavy))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(ToyButtonStyle(fill: .white, edge: Theme.glassLine, text: Theme.ink, height: 40))
            .frame(width: 44)
            .accessibilityLabel(tr("島へ戻る", "Back to island"))
            .accessibilityIdentifier("main.quit")
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(Theme.head(17)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
                Text(trf("%d 通・日の入り %@", "%d items · sunset %@", model.puzzle.mail.count, model.relaxedLabel))
                    .font(Theme.small(12)).foregroundStyle(.white.opacity(0.9)).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
            Button { model.drawNearest() } label: {
                if compact {
                    Image(systemName: "wand.and.stars").font(.system(size: 15, weight: .bold))
                } else {
                    Label(tr("近い順で引く", "Nearest first"), systemImage: "wand.and.stars").font(Theme.small(13))
                        .padding(.horizontal, 10)
                }
            }
            .buttonStyle(ToyButtonStyle(fill: Theme.seaFar, edge: Color(hex: 0x074854), text: .white, height: 36))
            .frame(width: compact ? 44 : 138)
            .accessibilityLabel(tr("近い順で引く", "Nearest first"))
            .disabled(model.walking)
            .accessibilityIdentifier("main.hint")
        }
    }
}

extension AppModel {
    /// 船着き場の小包の箱（受け取ったら消える）
    var crateVisible: Bool {
        guard puzzle.hasParcels else { return false }
        guard walking || result != nil, let picked = preview.pickedAt else { return true }
        return walked < picked
    }

    var relaxedLabel: String { limit > 9_999 ? tr("なし", "none") : Clock.label(limit) }
}

/// 太陽の進み：8:00 から日の入りまで。いまの道順で着く時刻と、速達の 12:00
struct SunBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let limit = model.limit
        let shown = model.walking || model.result != nil ? model.clock : model.preview.total
        let span = max(Double(limit > 9_999 ? max(model.preview.total, 600) : limit) * 1.15, 1)
        let late = shown > limit
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.walking ? tr("いま", "Now") : tr("帰る時刻", "Done at")).font(Theme.small(12)).foregroundStyle(Theme.inkSoft)
                Text(Clock.label(shown)).font(Theme.number(24)).foregroundStyle(late ? Theme.post : Theme.ink)
                    .lineLimit(1).fixedSize()
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: shown)
                Spacer()
                Text(trf("届く予定 %d/%d", "On route %d/%d", model.plannedCount, model.puzzle.mail.count))
                    .font(Theme.small(13)).foregroundStyle(model.plannedCount == model.puzzle.mail.count ? Theme.leafDeep : Theme.inkSoft)
            }
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [Theme.sun.opacity(0.35), Theme.dusk.opacity(0.45), Theme.night.opacity(0.4)], startPoint: .leading, endPoint: .trailing))
                    Capsule().fill(late ? Theme.post : Theme.sun)
                        .frame(width: max(10, min(w, w * CGFloat(Double(shown) / span))))
                        .animation(.snappy(duration: 0.25), value: shown)
                    // 速達の締め切り（12:00）
                    Rectangle().fill(Theme.express).frame(width: 2, height: 16)
                        .offset(x: w * CGFloat(Double(Clock.expressDeadline) / span) - 1)
                    // 日の入り
                    if limit < 9_999 {
                        Image(systemName: "sunset.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.dusk)
                            .offset(x: w * CGFloat(Double(limit) / span) - 8, y: -1)
                    }
                }
            }
            .frame(height: 12)
            HStack {
                Text("8:00").font(Theme.small(11)).foregroundStyle(Theme.inkFaint)
                Spacer()
                Text(tr("速達 12:00", "Express 12:00")).font(Theme.small(11)).foregroundStyle(Theme.express)
                Spacer()
                Text(trf("日の入り %@", "Sunset %@", model.relaxedLabel)).font(Theme.small(11)).foregroundStyle(Theme.dusk)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .glass()
        .accessibilityElement(children: .combine)
    }
}

/// 配達物の札（横に並べる）
struct MailStrip: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(model.puzzle.mail, id: \.self) { m in MailChip(mail: m) }
            }
            .padding(.horizontal, Theme.gapM)
            .padding(.vertical, 2)
        }
    }
}

struct MailChip: View {
    @Environment(AppModel.self) private var model
    let mail: Mail

    var body: some View {
        let r = Residents.get(mail.resident)
        let stop = model.preview.stops.first { $0.mail == mail }
        let done = model.walking || model.result != nil ? (stop.map { $0.step <= model.walked } ?? false) : false
        HStack(spacing: 5) {
            MailIcon(kind: mail.kind, size: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(r.name).font(Theme.small(12)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(stopLabel(stop)).font(Theme.small(11)).foregroundStyle(stop?.late == true ? Theme.post : Theme.inkSoft).lineLimit(1)
            }
            if done && stop?.late == false {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 13)).foregroundStyle(Theme.leafDeep)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).fill(done ? Theme.postSoft.opacity(0.6) : .white))
        .overlay(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous).strokeBorder(Color(hex: r.roof), lineWidth: 2))
        .accessibilityElement(children: .combine)
    }

    func stopLabel(_ stop: Walk.Stop?) -> String {
        guard let stop else {
            switch mail.kind {
            case .express: return tr("速達・12:00まで", "Express · by 12:00")
            case .parcel: return model.preview.pickedAt == nil ? tr("小包・船着き場で", "Parcel · at pier") : tr("小包", "Parcel")
            case .letter: return tr("手紙", "Letter")
            }
        }
        return stop.late ? tr("留守（遅れ）", "Missed (late)") : Clock.label(stop.at)
    }
}

/// 広い画面：配達物を縦に（住人の一言つき）
struct MailList: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("今日の配達物", "Today's bag")).font(Theme.head(15)).foregroundStyle(.white)
            ForEach(model.puzzle.mail, id: \.self) { m in
                HStack {
                    MailChip(mail: m)
                    Text(Residents.get(m.resident).role).font(Theme.small(12)).foregroundStyle(.white.opacity(0.9))
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

/// 道具を選ぶ（徒歩・自転車・小舟）
struct ToolPicker: View {
    @Environment(AppModel.self) private var model

    static func name(_ t: Tool) -> String {
        switch t {
        case .walk: tr("徒歩", "Walk")
        case .bike: tr("自転車", "Bike")
        case .boat: tr("小舟", "Boat")
        }
    }

    static func note(_ t: Tool) -> String {
        switch t {
        case .walk: tr("坂に強い", "Good on hills")
        case .bike: tr("平地が速い", "Fast on flat")
        case .boat: tr("浅瀬を渡る", "Crosses shallows")
        }
    }

    static func icon(_ t: Tool) -> String {
        switch t {
        case .walk: "figure.walk"
        case .bike: "bicycle"
        case .boat: "sailboat.fill"
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Tool.allCases, id: \.self) { t in
                let on = model.tool == t
                Button { model.choose(t) } label: {
                    VStack(spacing: 0) {
                        HStack(spacing: 4) {
                            Image(systemName: ToolPicker.icon(t)).font(.system(size: 14, weight: .bold))
                            Text(ToolPicker.name(t)).font(Theme.head(14))
                        }
                        Text(ToolPicker.note(t)).font(Theme.small(10)).opacity(0.85)
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                }
                .buttonStyle(ToyButtonStyle(fill: on ? Theme.stamp : .white, edge: on ? Color(hex: 0xC98B1C) : Theme.glassLine, text: Theme.ink, height: 46))
                .frame(maxWidth: .infinity)
                .disabled(model.walking)
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("main.tool." + t.rawValue)
            }
        }
    }
}

/// 下に固定：1 つ戻る・全部消す・出発
struct ActionBar: View {
    @Environment(AppModel.self) private var model
    /// 狭い列では「戻る」「消す」を絵だけにする（出発の幅を残す）
    var compact = false
    var body: some View {
        let side: CGFloat = compact ? 50 : 92
        HStack(spacing: 8) {
            Button { model.undo() } label: {
                if compact { Image(systemName: "arrow.uturn.backward") } else { Label(tr("戻る", "Undo"), systemImage: "arrow.uturn.backward") }
            }
                .buttonStyle(ToyButtonStyle.white)
                .frame(width: side)
                .accessibilityLabel(tr("戻る", "Undo"))
                .disabled(model.walking || model.draft.isEmpty)
                .accessibilityIdentifier("main.undo")
            Button { model.clearRoute() } label: {
                if compact { Image(systemName: "eraser") } else { Label(tr("消す", "Clear"), systemImage: "eraser") }
            }
                .buttonStyle(ToyButtonStyle.white)
                .frame(width: side)
                .accessibilityLabel(tr("消す", "Clear"))
                .disabled(model.walking || model.draft.isEmpty)
                .accessibilityIdentifier("main.clear")
            Button { model.depart() } label: {
                Label(model.walking ? tr("配達中…", "Delivering…") : tr("出発", "Go!"), systemImage: "paperplane.fill")
            }
            .buttonStyle(ToyButtonStyle())
            .frame(maxWidth: .infinity)
            .disabled(model.walking || model.draft.isEmpty)
            .accessibilityIdentifier("main.depart")
        }
    }
}

/// 地図：島・道順・郵便屋さん・浮かぶ文字・夕方の色
struct MapArea: View {
    @Environment(AppModel.self) private var model
    @State private var dragging = false

    var body: some View {
        let p = model.puzzle
        // 今日の配達先がある小島だけを見せる（地図を大きく）
        let today = Set(p.mail.map { World.islet(ofResident: $0.resident) }).subtracting([0])
        let vp = Viewport.around(open: today, teaser: nil)
        GeometryReader { geo in
            let size = geo.size
            let s = vp.tile(in: size)
            ZStack {
                IslandBase(viewport: vp, open: p.openIslets, blocked: p.blocked,
                           marks: Dictionary(uniqueKeysWithValues: p.mail.map { ($0.resident, $0.kind) }), showPier: model.crateVisible)
                    .equatable()
                RouteLayer(viewport: vp, route: model.draft.cells, walked: model.walked, bubbles: bubbles)
                // 夕方になると色が変わる
                Rectangle().fill(duskColor).allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.4), value: model.clock)
                PostmanFigure(tool: model.tool, outfit: model.outfitColor, size: s * 1.15)
                    .position(vp.center(model.draft.cells[min(model.walked, model.draft.cells.count - 1)], in: size))
                    .offset(y: -s * 0.25)
                    .animation(model.walking ? .linear(duration: 0.12) : .none, value: model.walked)
                    .allowsHitTesting(false)
                ForEach(model.pops) { pop in
                    Text(pop.text).font(Theme.head(max(11, s * 0.42)))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(pop.color))
                        .position(vp.center(pop.cell, in: size))
                        .offset(y: -s * 1.1)
                        .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity).combined(with: .offset(y: 10)), removal: .opacity))
                        .allowsHitTesting(false)
                }
                if model.draft.isEmpty && !model.walking {
                    Text(model.save.tutorialDone ? tr("郵便局から道をなぞろう", "Trace a route from the post office")
                         : tr("郵便局（赤い屋根）から、家まで指でなぞってみよう", "Drag from the post office (red roof) to each house"))
                        .font(Theme.head(14)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glass(Theme.radiusS)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 6)
                        .allowsHitTesting(false)
                }
                if let banner = model.banner {
                    Text(banner).font(Theme.title(22)).foregroundStyle(.white)
                        .padding(.horizontal, 18).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.night.opacity(0.85)))
                        .transition(.scale.combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: model.pops)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        if !dragging { dragging = true; model.beginStroke() }
                        if let cell = vp.cell(at: v.location, in: size) { model.touch(cell) }
                    }
                    .onEnded { _ in
                        dragging = false
                        model.endStroke()
                    }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("島の地図", "Island map"))
        .accessibilityValue(trf("道順 %d マス、届く予定 %d 通", "Route %d tiles, %d on route", model.draft.cells.count - 1, model.plannedCount))
        .accessibilityIdentifier("map")
    }

    var bubbles: [(Cell, String, Bool)] {
        guard !model.walking else { return [] }
        return model.preview.stops.map { (World.house(of: $0.mail.resident), Clock.label($0.at), $0.late) }
    }

    var duskColor: Color {
        let limit = Double(model.limit)
        guard model.walking || model.result != nil, limit < 9_999 else { return .clear }
        let t = Double(model.clock)
        if t > limit { return Theme.night.opacity(min(0.4, 0.2 + (t - limit) / limit)) }
        let k = max(0, (t - limit * 0.7) / (limit * 0.3))
        return Theme.dusk.opacity(0.22 * k)
    }
}
