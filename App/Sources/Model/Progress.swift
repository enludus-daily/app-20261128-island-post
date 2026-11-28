import Foundation

enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> String {
        key(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }

    /// 日付から決まる種（だれでも同じ日には同じ島の郵便）
    static func seed(_ key: String) -> UInt64 {
        var h: UInt64 = 1_469_598_103_934_665_603
        for b in key.utf8 { h = (h ^ UInt64(b)) &* 1_099_511_628_211 }
        return h
    }
}

/// 1 日の配達の記録
struct DayRecord: Codable, Equatable, Sendable {
    var delivered: Int
    var total: Int
    var minutes: Int
    var limit: Int
    var stars: Int
}

/// 配達の結果（画面の結果シートと、記録・仲良し度に使う）
struct DeliveryResult: Equatable, Sendable {
    var delivered: [Mail]
    var missed: [Mail]
    var minutes: Int
    var limit: Int
    var tool: Tool
    var isDaily: Bool
    var day: String?
    /// その日の初めての配達（記録と仲良し度が入る）
    var counts: Bool
    var gained: [Int: Int] = [:]
    var newGifts: [Gift] = []
    var newBridges: [Int] = []
    var streak = 0

    var stars: Int { Scoring.stars(delivered: delivered.count, total: delivered.count + missed.count, minutes: minutes, limit: limit) }
    var perfect: Bool { stars == 3 }
    var totalGained: Int { gained.values.reduce(0, +) }
}

enum Scoring {
    /// ★3：日暮れまでに全部 / ★2：全部届いたが日暮れを過ぎた、または 1 通だけ残った / ★1：半分以上
    static func stars(delivered: Int, total: Int, minutes: Int, limit: Int) -> Int {
        guard total > 0 else { return 0 }
        let missed = total - delivered
        if missed == 0 && minutes <= limit { return 3 }
        if missed == 0 || (missed == 1 && minutes <= limit) { return 2 }
        if delivered * 2 >= total { return 1 }
        return 0
    }

    /// 仲良し度：手紙 +1、速達 +2、小包 +2。日暮れまでに全部届けたら、全員にもう +1
    static func friendship(for mail: Mail, perfect: Bool) -> Int {
        let base = mail.kind == .letter ? 1 : 2
        return base + (perfect ? 1 : 0)
    }

    /// 住人ごとの仲良しの段（おみやげをくれる）
    static let levels = [2, 5, 9]

    static func level(_ points: Int) -> Int { levels.filter { points >= $0 }.count }
}

/// 端末に残すもの（UserDefaults に JSON で 1 つ）。保存は 1 日の終わりと、橋がかかったとき
struct SaveData: Codable, Equatable, Sendable {
    var friendship: [Int: Int] = [:]
    var gifts: Set<String> = []
    var days: [String: DayRecord] = [:]
    var streak = 0
    var bestStreak = 0
    var lastDaily: String?
    var deliveredTotal = 0
    var practiceCount = 0
    /// 橋がかかったのを見せた小島（かかる演出を 1 回だけにする）
    var bridgesShown: Set<Int> = []
    var tutorialDone = false
    var outfit = 0
    /// その日の毎日の島を作ったときに開いていた小島（あとで橋がかかっても、同じ日の問題は変えない）
    var dailyOpen: [String: Set<Int>] = [:]
    /// Pro の小島をおためしで配った日
    var trialDay: String?
    /// 課金の画面を自動で出した日（1 日 1 回まで）
    var paywallDay: String?

    var totalFriendship: Int { friendship.values.reduce(0, +) }

    /// 仲良し度の合計で橋がかかる小島（Pro の小島は Pro のときだけ）
    func openIslets(pro: Bool) -> Set<Int> {
        var out = Set<Int>()
        for islet in World.isletOrder {
            guard totalFriendship >= World.bridgeCost(islet) else { break }
            if !World.freeIslets.contains(islet) && !pro { break }
            out.insert(islet)
        }
        return out
    }

    /// 次にかかる橋（なければ nil）
    func nextIslet(pro: Bool) -> Int? {
        World.isletOrder.first { !openIslets(pro: pro).contains($0) }
    }

    /// 無料の小島を全部開けて、次が Pro の小島になったか（課金の画面を出す合図）
    func reachedProBridge(pro: Bool) -> Bool {
        !pro && totalFriendship >= World.bridgeCost(4)
    }

    mutating func refreshStreak(today: String, yesterday: String) {
        if lastDaily != today && lastDaily != yesterday { streak = 0 }
    }

    /// 配達を記録して、仲良し度・おみやげ・橋を足す
    mutating func apply(_ result: inout DeliveryResult, today: String, yesterday: String, pro: Bool) {
        guard result.counts else { return }
        let before = openIslets(pro: pro)
        let perfect = result.perfect
        for mail in result.delivered {
            let add = Scoring.friendship(for: mail, perfect: perfect)
            let old = friendship[mail.resident, default: 0]
            let new = old + add
            friendship[mail.resident] = new
            result.gained[mail.resident, default: 0] += add
            // 段が上がったら、おみやげ
            let resident = Residents.get(mail.resident)
            for lv in Scoring.level(old)..<Scoring.level(new) where lv < resident.gifts.count {
                let gift = resident.gifts[lv]
                if !gifts.contains(gift.id) {
                    gifts.insert(gift.id)
                    result.newGifts.append(gift)
                }
            }
        }
        deliveredTotal += result.delivered.count
        if result.isDaily, let day = result.day {
            days[day] = DayRecord(delivered: result.delivered.count, total: result.delivered.count + result.missed.count,
                                  minutes: result.minutes, limit: result.limit, stars: result.stars)
            if day == today {
                if lastDaily == yesterday { streak += 1 } else if lastDaily != today { streak = 1 }
                lastDaily = today
                bestStreak = max(bestStreak, streak)
            }
        } else {
            practiceCount += 1
        }
        result.streak = streak
        // 古い記録を軽くする（毎日の島の小島の控えは 40 日ぶんだけ）
        if dailyOpen.count > 40 {
            for key in dailyOpen.keys.sorted().prefix(dailyOpen.count - 40) { dailyOpen[key] = nil }
        }
        result.newBridges = openIslets(pro: pro).subtracting(before).sorted()
    }
}
