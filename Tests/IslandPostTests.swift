import Foundation
import Testing
@testable import IslandPost

/// 毎日の問題を何日ぶんか作る（本島だけ・小島 1 つ）
private func days(_ count: Int, open: Set<Int>, from start: Int = 0) -> [Puzzle] {
    (start..<(start + count)).map { PuzzleMaker.make(seed: Days.seed("day-\($0)"), open: open) }
}

struct WorldTests {
    @Test func everyResidentHasOneHouseAndTheMapIsRectangular() {
        #expect(World.map.count == World.rows)
        #expect(World.map.allSatisfy { $0.count == World.cols })
        #expect(Set(World.houses).count == 24)
        #expect(Residents.all.count == 24)
        #expect(Residents.allGifts.count == 72)
        #expect(Set(Residents.allGifts.map(\.id)).count == 72)
    }

    @Test func freeIsletsHoldTwelveResidentsAndProDoublesIt() {
        let free = (0..<24).filter { [0, 1, 2, 3].contains(World.islet(ofResident: $0)) }
        #expect(free.count == 12)
        #expect(Set((0..<24).map { World.islet(ofResident: $0) }) == Set(0...8))
    }

    @Test func bridgesAreClosedUntilTheIsletOpens() {
        let closed = Puzzle(seed: 1, mail: [], blocked: [], openIslets: [], limit: 0, best: 0, bestTool: .walk)
        let open = Puzzle(seed: 1, mail: [], blocked: [], openIslets: [1], limit: 0, best: 0, bestTool: .walk)
        let lighthouseHouse = World.house(of: 8)
        #expect(Solver.paths(from: World.office, puzzle: closed, tool: .walk, carrying: 0).dist[lighthouseHouse] == nil)
        #expect(Solver.paths(from: World.office, puzzle: open, tool: .walk, carrying: 0).dist[lighthouseHouse] != nil)
    }
}

struct RuleTests {
    @Test func dailyPuzzleIsTheSameForEveryoneOnTheSameDay() {
        let a = PuzzleMaker.make(seed: Days.seed("2026-11-28"), open: [])
        let b = PuzzleMaker.make(seed: Days.seed("2026-11-28"), open: [])
        #expect(a == b)
        #expect(a.mail.count == 6)
        #expect(a.mail.contains { $0.kind == .express })
    }

    @Test func sunsetIsTheBestRouteTimesOnePointOneFive() {
        for p in days(10, open: []) {
            #expect(Double(p.limit) >= Double(p.best) * 1.15)
            #expect(Double(p.limit) < Double(p.best) * 1.15 + 5)
            // 解き手の道順は日暮れまでに全部届く（解ける問題しか出さない）
            let answer = Solver.bestAnswer(p)!
            #expect(Walker.walk(answer.route, puzzle: p, tool: answer.tool).perfect(in: p))
        }
    }

    /// うれしい：近い順に回るだけでは、3〜5 割の日で間に合わない（上手な順番を考えると届く）
    @Test(arguments: [Set<Int>(), [1]])
    func nearestFirstFailsOnThirtyToFiftyPercentOfDays(open: Set<Int>) {
        let puzzles = days(40, open: open)
        let failed = puzzles.filter { p in
            !Tool.allCases.contains { tool in Walker.walk(Solver.greedy(p, tool: tool), puzzle: p, tool: tool).perfect(in: p) }
        }.count
        let rate = Double(failed) / Double(puzzles.count)
        #expect(rate >= 0.3 && rate <= 0.55, "近い順の失敗 \(rate)")
    }

    /// 惜しい：速達を後回しにする道順では、必ず 1 通残る
    @Test func leavingExpressForLastAlwaysMissesOne() {
        for p in days(30, open: []) {
            let late = Solver.bestAnswer(p, order: .expressLast)!
            let walk = Walker.walk(late.route, puzzle: p, tool: late.tool)
            #expect(walk.stops.contains { $0.late })
            #expect(!walk.perfect(in: p))
        }
    }

    /// 怖い：小包を最初に受け取ると、平均 10% 以上遅い
    @Test func pickingParcelsFirstIsAtLeastTenPercentSlower() {
        var ratios: [Double] = []
        for p in days(40, open: []) where p.hasParcels {
            let first = Solver.bestAnswer(p, order: .pierFirst)!
            ratios.append(Double(first.time) / Double(p.best))
        }
        let mean = ratios.reduce(0, +) / Double(ratios.count)
        #expect(mean >= 1.10, "平均 \(mean)")
    }

    /// 道具はどれも勝つ日がある（選ぶ意味がある）
    @Test func everyToolIsTheBestOnSomeDays() {
        let tools = Set(days(60, open: []).map(\.bestTool))
        #expect(tools == Set(Tool.allCases))
    }

    @Test func carryingParcelsSlowsEveryStep() {
        #expect(Clock.stepCost(into: .grass, tool: .walk, carrying: 0) == 10)
        #expect(Clock.stepCost(into: .grass, tool: .walk, carrying: 2) == 18)
        #expect(Clock.stepCost(into: .grass, tool: .bike, carrying: 2)! > Clock.stepCost(into: .grass, tool: .walk, carrying: 2)!)
        #expect(Clock.stepCost(into: .shallow, tool: .walk, carrying: 0) == nil)
        #expect(Clock.stepCost(into: .shallow, tool: .boat, carrying: 0) != nil)
        #expect(Clock.stepCost(into: .hill, tool: .bike, carrying: 0)! > Clock.stepCost(into: .hill, tool: .walk, carrying: 0)!)
    }

    @Test func parcelsAreOnlyDeliveredAfterThePier() {
        let parcelTo = World.house(of: 0)
        let p = Puzzle(seed: 1, mail: [Mail(resident: 0, kind: .parcel)], blocked: [], openIslets: [], limit: 999, best: 0, bestTool: .walk)
        let direct = RouteDraft.shortest(from: World.office, to: parcelTo, puzzle: p, tool: .walk)!
        #expect(Walker.walk(direct, puzzle: p, tool: .walk).stops.isEmpty)
        let viaPier = RouteDraft.shortest(from: World.office, to: World.pier, puzzle: p, tool: .walk)!
            + RouteDraft.shortest(from: World.pier, to: parcelTo, puzzle: p, tool: .walk)!.dropFirst()
        let walk = Walker.walk(viaPier, puzzle: p, tool: .walk)
        #expect(walk.stops.map(\.mail.resident) == [0])
        #expect(walk.pickedAt != nil)
    }

    @Test func aBrokenRouteIsInvalid() {
        let p = days(1, open: [])[0]
        #expect(!Walker.walk([World.office, Cell(0, 0)], puzzle: p, tool: .walk).valid)
        #expect(!Walker.walk([Cell(1, 1)], puzzle: p, tool: .walk).valid)
    }
}

struct DraftTests {
    let p = PuzzleMaker.make(seed: 7, open: [])

    @Test func touchingAFarCellFillsTheShortestPath() {
        var d = RouteDraft()
        d.beginStroke()
        let target = World.house(of: p.mail[0].resident)
        let moved = d.touch(target, puzzle: p, tool: .walk)
        #expect(moved)
        d.endStroke()
        #expect(d.last == target)
        #expect(zip(d.cells, d.cells.dropFirst()).allSatisfy { $0.isNeighbor(of: $1) })
    }

    @Test func goingBackOneCellErasesIt() {
        var d = RouteDraft()
        d.beginStroke()
        let next = World.office.neighbors.first { p.passable($0, tool: .walk) }!
        d.touch(next, puzzle: p, tool: .walk)
        #expect(d.cells.count == 2)
        d.touch(World.office, puzzle: p, tool: .walk)
        #expect(d.cells.count == 1)
    }

    @Test func undoRemovesTheLastStrokeAndClearKeepsTheOffice() {
        var d = RouteDraft()
        d.beginStroke(); d.touch(World.house(of: 3), puzzle: p, tool: .walk); d.endStroke()
        let afterFirst = d.cells
        d.beginStroke(); d.touch(World.house(of: 0), puzzle: p, tool: .walk); d.endStroke()
        d.undo()
        #expect(d.cells == afterFirst)
        d.clear()
        #expect(d.cells == [World.office])
    }

    @Test func seaAndClosedBridgesCannotBeDrawn() {
        var d = RouteDraft()
        let sea = d.touch(Cell(0, 0), puzzle: p, tool: .walk)
        let islet = d.touch(World.house(of: 8), puzzle: p, tool: .walk)
        #expect(!sea && !islet)
    }
}

struct ProgressTests {
    func result(_ delivered: [Mail], missed: [Mail] = [], minutes: Int = 100, limit: Int = 200, daily: Bool = true, day: String = "2026-11-28") -> DeliveryResult {
        DeliveryResult(delivered: delivered, missed: missed, minutes: minutes, limit: limit, tool: .walk, isDaily: daily, day: day, counts: true)
    }

    @Test func starsFollowTheRules() {
        #expect(Scoring.stars(delivered: 6, total: 6, minutes: 300, limit: 300) == 3)
        #expect(Scoring.stars(delivered: 6, total: 6, minutes: 301, limit: 300) == 2)
        #expect(Scoring.stars(delivered: 5, total: 6, minutes: 200, limit: 300) == 2)
        #expect(Scoring.stars(delivered: 3, total: 6, minutes: 400, limit: 300) == 1)
        #expect(Scoring.stars(delivered: 1, total: 6, minutes: 100, limit: 300) == 0)
    }

    @Test func friendshipGrowsAndGiftsArriveAtLevels() {
        var save = SaveData()
        var r = result([Mail(resident: 0, kind: .parcel)])
        save.apply(&r, today: "2026-11-28", yesterday: "2026-11-27", pro: false)
        // 小包 2 ＋ 全部届いた 1 = 3 → 段 1（2 以上）でおみやげ 1 つ
        #expect(save.friendship[0] == 3)
        #expect(r.newGifts.map(\.id) == ["a1"])
        #expect(save.days["2026-11-28"]?.stars == 3)
        #expect(save.streak == 1)
    }

    @Test func streakContinuesOnlyOnConsecutiveDays() {
        var save = SaveData()
        var r1 = result([Mail(resident: 1, kind: .letter)], day: "2026-11-27")
        save.apply(&r1, today: "2026-11-27", yesterday: "2026-11-26", pro: false)
        var r2 = result([Mail(resident: 1, kind: .letter)], day: "2026-11-28")
        save.apply(&r2, today: "2026-11-28", yesterday: "2026-11-27", pro: false)
        #expect(save.streak == 2)
        save.refreshStreak(today: "2026-11-30", yesterday: "2026-11-29")
        #expect(save.streak == 0)
        #expect(save.bestStreak == 2)
    }

    @Test func bridgesOpenWithFriendshipAndProIsletsNeedPro() {
        var save = SaveData()
        save.friendship = [0: 12]
        #expect(save.openIslets(pro: false) == [1])
        save.friendship = [0: 90]
        #expect(save.openIslets(pro: false) == [1, 2, 3])
        #expect(save.reachedProBridge(pro: false))
        #expect(save.openIslets(pro: true) == [1, 2, 3, 4])
        #expect(save.nextIslet(pro: true) == 5)
    }

    @Test func aResultThatDoesNotCountChangesNothing() {
        var save = SaveData()
        var r = result([Mail(resident: 0, kind: .letter)])
        r.counts = false
        save.apply(&r, today: "2026-11-28", yesterday: "2026-11-27", pro: false)
        #expect(save == SaveData())
    }

    @Test func newBridgesAreReported() {
        var save = SaveData()
        save.friendship = [0: 10]
        var r = result([Mail(resident: 1, kind: .express)])
        save.apply(&r, today: "2026-11-28", yesterday: "2026-11-27", pro: false)
        #expect(r.newBridges == [1])
    }

    @Test func saveRoundTripsThroughJSON() throws {
        var save = SaveData()
        save.friendship = [3: 4]
        save.gifts = ["d1"]
        save.days["2026-11-28"] = DayRecord(delivered: 5, total: 6, minutes: 300, limit: 320, stars: 2)
        let data = try JSONEncoder().encode(save)
        let back = try JSONDecoder().decode(SaveData.self, from: data)
        #expect(back == save)
    }
}
