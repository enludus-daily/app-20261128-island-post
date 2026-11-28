import Foundation
import Observation
import SwiftUI

enum Screen: Equatable { case home, play }

enum Sheet: String, Identifiable {
    case result, residents, gifts, days, settings, paywall
    var id: String { rawValue }
}

/// 遊び方（毎日の島・過去の日・練習）
enum RunKind: Equatable {
    case daily(String)
    case past(String)
    case practice
    case trial

    var isDaily: Bool { if case .daily = self { true } else { false } }
    var day: String? {
        switch self {
        case .daily(let d), .past(let d): d
        default: nil
        }
    }
}

/// 地図の上に浮かぶ文字（+♥ など）
struct Pop: Identifiable, Equatable {
    let id = UUID()
    var cell: Cell
    var text: String
    var color: Color
}

@MainActor
@Observable
final class AppModel {
    // 保存
    var save: SaveData
    private let persists: Bool
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    var relaxed = false

    // 画面
    var screen: Screen = .home
    var activeSheet: Sheet?
    var onboardingPage = 0
    var still = false
    var reduceMotion = false
    var now: Date

    // 課金
    let purchases: PurchaseStore
    var isPro = false
    var forcePro = false

    // 配達中
    var run: RunKind = .practice
    var puzzle: Puzzle
    var tool: Tool = .walk
    var draft = RouteDraft()
    var walking = false
    var walked = 0
    var clock = 0
    var preview: Walk
    var result: DeliveryResult?
    var pops: [Pop] = []
    var banner: String?
    private var walkTask: Task<Void, Never>?

    // 手応えの合図（README の表）
    var pressTick = 0
    var deliverTick = 0
    var lateTick = 0
    var perfectTick = 0
    var bridgeTick = 0

    let calendar = Calendar.current

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        if persists, let data = d.data(forKey: "save.v1"), let s = try? JSONDecoder().decode(SaveData.self, from: data) {
            save = s
        } else {
            save = SaveData()
        }
        onboarded = persists ? d.bool(forKey: "onboarded") : false
        soundOn = persists ? (d.object(forKey: "soundOn") as? Bool ?? true) : true
        hapticsOn = persists ? (d.object(forKey: "hapticsOn") as? Bool ?? true) : true
        let bundle = Bundle.main.bundleIdentifier ?? "com.enludus.daily.021"
        purchases = PurchaseStore(productIDs: [ProductID.pro(bundleID: bundle)], proProductIDs: [ProductID.pro(bundleID: bundle)])
        let p = Puzzle(seed: 0, mail: [], blocked: [], openIslets: [], limit: 0, best: 0, bestTool: .walk)
        puzzle = p
        preview = Walker.walk([World.office], puzzle: p, tool: .walk)
    }

    // MARK: 日付

    var today: String { Days.key(now, calendar: calendar) }
    var yesterday: String { Days.offset(now, days: -1, calendar: calendar) }
    var pro: Bool { isPro || forcePro }
    var openIslets: Set<Int> { save.openIslets(pro: pro) }

    func syncPro() { isPro = purchases.entitlements.isPro }

    func persist() {
        guard persists, let data = try? JSONEncoder().encode(save) else { return }
        UserDefaults.standard.set(data, forKey: "save.v1")
    }

    /// 作った問題の控え（毎回作り直すと重いので。日付と小島で決まる）
    @ObservationIgnored private var cache: [String: Puzzle] = [:]

    private func makePuzzle(seedKey: String, open: Set<Int>) -> Puzzle {
        let key = seedKey + "|" + open.sorted().map(String.init).joined(separator: ",")
        if let p = cache[key] { return p }
        let p = PuzzleMaker.make(seed: Days.seed(seedKey), open: open)
        cache[key] = p
        return p
    }

    /// 毎日の島（その日に初めて作ったときの小島で決まる）。画面を描く間は保存を書き換えない
    func dailyPuzzle(_ day: String) -> Puzzle {
        makePuzzle(seedKey: day, open: save.dailyOpen[day] ?? openIslets)
    }

    /// その日の小島を控える（起動したとき・日付が変わったとき）
    func prepareToday() {
        if save.dailyOpen[today] == nil {
            save.dailyOpen[today] = openIslets
        }
    }

    var todayPuzzle: Puzzle { dailyPuzzle(today) }
    var playedToday: Bool { save.days[today] != nil }

    // MARK: 始める

    func startDaily() {
        prepareToday()
        start(dailyPuzzle(today), run: .daily(today))
    }

    func startPast(_ day: String) {
        guard pro else { activeSheet = .paywall; return }
        activeSheet = nil
        start(makePuzzle(seedKey: day, open: openIslets), run: .past(day))
    }

    func startPractice() {
        start(PuzzleMaker.make(seed: UInt64.random(in: 1...UInt64.max / 2), open: openIslets), run: .practice)
    }

    /// Pro の小島を 1 回だけ試す（1 日 1 回）
    func startTrial() {
        guard let next = save.nextIslet(pro: true), !World.freeIslets.contains(next) else { return }
        save.trialDay = today
        persist()
        activeSheet = nil
        var open = openIslets
        open.insert(next)
        start(makePuzzle(seedKey: "trial-" + today, open: open), run: .trial)
    }

    /// 近い順に回る道を引く（ヒント。近い順だと間に合わない日もある）
    func drawNearest() {
        guard !walking else { return }
        draft.set(Solver.greedy(puzzle, tool: tool))
        refreshPreview()
        pressTick += 1
        sound(.tap)
    }

    var canTrial: Bool { !pro && save.trialDay != today && save.reachedProBridge(pro: false) }

    func start(_ p: Puzzle, run: RunKind) {
        walkTask?.cancel()
        puzzle = p
        self.run = run
        tool = .walk
        draft = RouteDraft()
        walking = false
        walked = 0
        clock = 0
        result = nil
        pops = []
        banner = nil
        refreshPreview()
        screen = .play
        sound(.tap)
    }

    func quit() {
        walkTask?.cancel()
        walking = false
        screen = .home
        pressTick += 1
    }

    // MARK: なぞる

    var limit: Int { relaxed && !run.isDaily ? 99_999 : puzzle.limit }

    func refreshPreview() {
        preview = Walker.walk(draft.cells, puzzle: puzzle, tool: tool)
    }

    func beginStroke() { draft.beginStroke() }

    func touch(_ cell: Cell) {
        guard !walking else { return }
        let before = draft.cells.count
        if draft.touch(cell, puzzle: puzzle, tool: tool) {
            refreshPreview()
            if draft.cells.count > before {
                sound(.tick)
                // 家に届く道になったら、ぽんと鳴らす
                if let stop = preview.stops.last, stop.step >= before, stop.step < draft.cells.count { pressTick += 1 }
            }
        }
    }

    func endStroke() { draft.endStroke() }

    func undo() {
        guard !walking else { return }
        draft.undo()
        refreshPreview()
        pressTick += 1
        sound(.tap)
    }

    func clearRoute() {
        guard !walking else { return }
        draft.clear()
        refreshPreview()
        pressTick += 1
        sound(.tap)
    }

    func choose(_ t: Tool) {
        guard !walking, t != tool else { return }
        tool = t
        draft.trim(puzzle: puzzle, tool: t)
        refreshPreview()
        pressTick += 1
        sound(.tap)
    }

    /// いまの道順で、届く予定の数
    var plannedCount: Int { preview.stops.filter { !$0.late }.count }
    var plannedLate: Bool { preview.total > limit }

    // MARK: 出発

    func depart() {
        guard !walking, draft.cells.count > 1 else { return }
        walking = true
        walked = 0
        clock = 0
        pops = []
        sound(.start)
        pressTick += 1
        let route = draft.cells
        let walk = preview
        let fast = Launch.isFreshUITest || reduceMotion
        walkTask = Task { [weak self] in
            var sunsetRung = false
            for i in 1..<route.count {
                let step: Double = fast ? 0.02 : (route.count > 60 ? 0.09 : 0.13)
                try? await Task.sleep(for: .milliseconds(Int(step * 1000)))
                guard let self, !Task.isCancelled else { return }
                self.walked = i
                self.clock = walk.times[min(i, walk.times.count - 1)]
                if i == walk.pickedAt {
                    self.pop(route[i], tr("小包を受け取った", "Parcels picked up"), Theme.parcel)
                    self.sound(.pickup)
                }
                for stop in walk.stops where stop.step == i {
                    self.arrive(stop)
                }
                if !sunsetRung && self.clock > self.limit {
                    sunsetRung = true
                    self.banner = tr("日が暮れた…", "The sun has set…")
                    self.sound(.sunset)
                    self.lateTick += 1
                }
            }
            try? await Task.sleep(for: .milliseconds(fast ? 100 : 600))
            guard let self, !Task.isCancelled else { return }
            self.finish(walk)
        }
    }

    private func arrive(_ stop: Walk.Stop) {
        let r = Residents.get(stop.mail.resident)
        if stop.late {
            pop(r.home, tr("留守…", "Not home…"), Theme.inkSoft)
            sound(.late)
            lateTick += 1
        } else {
            pop(r.home, "+♥ " + r.name, Theme.heart)
            switch stop.mail.kind {
            case .letter: sound(.letter)
            case .express: sound(.express)
            case .parcel: sound(.parcel)
            }
            deliverTick += 1
        }
    }

    func pop(_ cell: Cell, _ text: String, _ color: Color) {
        let p = Pop(cell: cell, text: text, color: color)
        pops.append(p)
        if pops.count > 4 { pops.removeFirst(pops.count - 4) }
        guard !still else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1400))
            self?.pops.removeAll { $0.id == p.id }
        }
    }

    func finish(_ walk: Walk) {
        walking = false
        let delivered = walk.delivered(in: puzzle)
        let missed = walk.missed(in: puzzle)
        let counts: Bool
        switch run {
        case .daily(let d): counts = save.days[d] == nil
        case .past(let d): counts = save.days[d] == nil
        case .practice, .trial:
            // 練習は、日暮れまでに全部届けたときだけ仲良し度が入る
            counts = walk.perfect(in: puzzle) && !relaxed
        }
        var r = DeliveryResult(delivered: delivered, missed: missed, minutes: walk.total, limit: limit, tool: tool,
                               isDaily: run.day != nil, day: run.day, counts: counts)
        save.apply(&r, today: today, yesterday: yesterday, pro: pro)
        if !r.newBridges.isEmpty { save.bridgesShown.formUnion(r.newBridges); bridgeTick += 1; sound(.bridge) }
        if r.counts && !save.tutorialDone { save.tutorialDone = true }
        persist()
        result = r
        if r.perfect { perfectTick += 1; sound(.perfect) }
        else if !r.newGifts.isEmpty { sound(.gift) }
        activeSheet = .result
    }

    /// 結果を閉じた：島へ戻る。Pro の橋まで来ていたら、その日に 1 回だけ課金の画面
    func resultClosed() {
        activeSheet = nil
        screen = .home
        if save.reachedProBridge(pro: pro) && save.paywallDay != today && !pro {
            save.paywallDay = today
            persist()
            Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                self?.activeSheet = .paywall
            }
        }
    }

    func retry() {
        let p = puzzle, r = run
        activeSheet = nil
        start(p, run: r == .trial ? .practice : r)
    }

    // MARK: 手応え

    func sound(_ cue: SoundBox.Cue) {
        guard !still else { return }
        SoundBox.shared.play(cue, on: soundOn)
    }

    var outfitColor: Color { AppModel.outfits[min(save.outfit, AppModel.outfits.count - 1)] }
    static let outfits: [Color] = [Color(hex: 0x2F80ED), Color(hex: 0x27AE60), Color(hex: 0xF2994A), Color(hex: 0x9B51E0), Color(hex: 0x123F47)]

    // MARK: 撮影・デモ

    func stage(route: [Cell], tool t: Tool, walkedTo: Int? = nil) {
        tool = t
        draft.set(route)
        refreshPreview()
        if let w = walkedTo {
            walked = min(w, route.count - 1)
            clock = preview.times[walked]
        }
    }
}
