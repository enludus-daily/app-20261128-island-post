import SwiftUI

@main
struct IslandPostApp: App {
    /// アプリ全体で 1 つだけ（App の init は何度も呼ばれることがあるので、ここで作り直さない）
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        // UI テストでは画面の切り替えの動きを止める（消えていく部品を XCUITest が拾って「押せない」と落ちないように）
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 昼の島の色を自前で描くので、ライトに固定する
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.result != nil && model.screen == .play && !model.walking { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents([.large])
                .interactiveDismissDisabled(sheet == .result)
        }
        // 手応えの表（README）：押す・届いた・留守/日暮れ・全部届いた・橋がかかった
        .sensoryFeedback(trigger: model.pressTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.deliverTick) { _, _ in model.hapticsOn ? .impact(weight: .light, intensity: 0.7) : nil }
        .sensoryFeedback(trigger: model.lateTick) { _, _ in model.hapticsOn ? .warning : nil }
        .sensoryFeedback(trigger: model.perfectTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.bridgeTick) { _, _ in model.hapticsOn ? .impact(weight: .heavy) : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .task { await Launch.run(model) }
        .task { await model.purchases.load(); model.syncPro() }
        .onAppear {
            model.reduceMotion = reduceMotion
            if !model.still && !Launch.isDemo { model.prepareToday(); model.persist() }
        }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, phase == .active else { return }
            model.now = Date()
            model.save.refreshStreak(today: model.today, yesterday: model.yesterday)
            model.prepareToday()
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.environment(\.horizontalSizeClass, .regular) } else { content }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、今日の郵便が毎回同じになるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 9, minute: 30)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            let model = AppModel(persists: false, now: stageDate())
            model.soundOn = false
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        if isDemo { model.save.tutorialDone = true }
        model.prepareToday()
        return model
    }

    /// 見本：遊んで 5 日目くらい（灯台の小島に橋がかかった）
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        s.friendship = [0: 4, 1: 3, 2: 6, 3: 2, 4: 3, 5: 1, 6: 2, 7: 5, 8: 1]
        s.gifts = ["a1", "b1", "c1", "c2", "e1", "h1", "h2", "g1"]
        s.streak = 4
        s.bestStreak = 6
        s.lastDaily = model.yesterday
        s.tutorialDone = true
        s.deliveredTotal = 27
        s.bridgesShown = [1]
        for (i, v) in [3, 2, 0, 3, 3].enumerated() where v > 0 {
            s.days[Days.offset(model.now, days: -(5 - i), calendar: model.calendar)] = DayRecord(delivered: v == 3 ? 6 : 5, total: 6, minutes: 300 + i * 20, limit: 330, stars: v)
        }
        return s
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        let daily = model.todayPuzzle
        let best = Solver.bestAnswer(daily)
        switch scene {
        case "play", "wide":
            model.start(daily, run: .daily(model.today))
            if let best { model.stage(route: Array(best.route.prefix(best.route.count * 2 / 3)), tool: best.tool) }
        case "walking":
            model.start(daily, run: .daily(model.today))
            if let best {
                model.stage(route: best.route, tool: best.tool, walkedTo: best.route.count / 2)
                model.walking = true
                if let stop = model.preview.stops.last(where: { $0.step <= model.walked }) {
                    let r = Residents.get(stop.mail.resident)
                    model.pop(r.home, "+♥ " + r.name, Theme.heart)
                }
            }
        case "dusk":
            // 近い順の道で日が暮れたところ
            model.start(daily, run: .daily(model.today))
            let route = Solver.greedy(daily, tool: .walk)
            model.stage(route: route, tool: .walk, walkedTo: route.count - 2)
            model.walking = true
            if model.clock > model.limit { model.banner = tr("日が暮れた…", "The sun has set…") }
        case "result":
            model.start(daily, run: .daily(model.today))
            if let best { model.stage(route: best.route, tool: best.tool, walkedTo: best.route.count - 1) }
            var r = DeliveryResult(delivered: daily.mail, missed: [], minutes: best?.time ?? 300, limit: daily.limit, tool: best?.tool ?? .walk,
                                   isDaily: true, day: model.today, counts: true)
            r.gained = Dictionary(uniqueKeysWithValues: daily.mail.map { ($0.resident, Scoring.friendship(for: $0, perfect: true)) })
            r.newGifts = [Residents.get(3).gifts[0], Residents.get(5).gifts[0]]
            r.newBridges = [2]
            r.streak = 5
            model.result = r
            model.activeSheet = .result
        case "pro":
            model.forcePro = true
            let p = PuzzleMaker.make(seed: 99, open: [1, 2, 3, 4])
            model.start(p, run: .practice)
            if let a = Solver.bestAnswer(p) { model.stage(route: Array(a.route.prefix(a.route.count / 2)), tool: a.tool) }
        case "residents": model.activeSheet = .residents
        case "gifts": model.activeSheet = .gifts
        case "days": model.activeSheet = .days
        case "settings": model.activeSheet = .settings
        case "paywall":
            model.save.friendship[0] = 90
            model.activeSheet = .paywall
        default: break
        }
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 18 秒）
/// 島と今日の郵便 → 道順を指でなぞる（上手な道順）→ 出発して配る → 全部届いた結果
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.soundOn = true
        model.onboarded = true
        await wait(2.0)
        model.startDaily()
        await wait(1.0)
        guard let best = Solver.bestAnswer(model.puzzle) else { return }
        model.choose(best.tool)
        await wait(0.6)
        // なぞる（1 マス 0.07 秒）
        model.beginStroke()
        for cell in best.route.dropFirst() {
            model.touch(cell)
            await wait(0.07)
        }
        model.endStroke()
        await wait(1.0)
        model.depart()
    }
}
