import SwiftUI
import Combine

// MARK: - 数据模型

struct StudyCard: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var content: String
    var course: String = "默认课程"
    var favorite: Bool = false
    var done: Bool = false
    var createdAt: Date = Date()
    /// 艾宾浩斯复习阶段 0..6
    var reviewStage: Int = 0
    var lastReview: Date? = nil

    /// 下次复习时间（艾宾浩斯：5min/30min/12h/1d/2d/4d/7d）
    var nextReview: Date? {
        guard !done else { return nil }
        let intervals: [TimeInterval] = [300, 1800, 43200, 86400, 172800, 345600, 604800]
        let base = lastReview ?? createdAt
        let idx = min(reviewStage, intervals.count - 1)
        return base.addingTimeInterval(intervals[idx])
    }

    var isDue: Bool {
        guard let d = nextReview else { return false }
        return d <= Date()
    }

    /// 复习间隔的可读描述
    var intervalText: String {
        let names = ["5分钟", "30分钟", "12小时", "1天", "2天", "4天", "7天"]
        return names[min(reviewStage, names.count - 1)]
    }
}

struct DailyRecord: Codable, Equatable {
    var date: String // yyyy-MM-dd
    var studied: Int = 0
    var reviewed: Int = 0
}

// MARK: - 存储

@MainActor
final class Store: ObservableObject {
    static let shared = Store()

    @Published var cards: [StudyCard] = []
    @Published var records: [DailyRecord] = []
    @Published var xp: Int = 0
    @Published var dailyGoal: Int = 10
    @Published var fontSize: Double = 17
    @Published var speechRate: Double = 0.5
    @Published var themeRaw: Int = 0 // 0跟随 1浅色 2深色
    @Published var glowOn: Bool = true
    @Published var streak: Int = 0
    @Published var lastActiveDay: String = ""

    private let key = "beishu.store.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var colorScheme: ColorScheme? {
        switch themeRaw {
        case 1: return .light
        case 2: return .dark
        default: return nil
        }
    }

    var level: Int { xp / 100 + 1 }
    var levelProgress: Double { Double(xp % 100) / 100.0 }
    var levelTitle: String {
        let titles = ["初学乍练", "渐入佳境", "融会贯通", "炉火纯青", "出神入化", "登峰造极", "背无止境"]
        return titles[min(level - 1, titles.count - 1)]
    }

    var todayKey: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    var todayRecord: DailyRecord {
        if let i = records.firstIndex(where: { $0.date == todayKey }) {
            return records[i]
        }
        return DailyRecord(date: todayKey)
    }

    var dueCards: [StudyCard] {
        cards.filter { !$0.done && $0.isDue }
    }

    var favoriteCards: [StudyCard] { cards.filter { $0.favorite } }

    // MARK: 持久化

    func load() {
        if let data = defaults.data(forKey: key),
           let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            cards = snap.cards
            records = snap.records
            xp = snap.xp
            dailyGoal = snap.dailyGoal
            fontSize = snap.fontSize
            speechRate = snap.speechRate
            themeRaw = snap.themeRaw
            glowOn = snap.glowOn
            streak = snap.streak
            lastActiveDay = snap.lastActiveDay
        }
        // 兼容旧存档缺字段
        if dailyGoal <= 0 { dailyGoal = 10 }
        if fontSize < 12 { fontSize = 17 }
        checkStreak()
    }

    func save() {
        let snap = Snapshot(cards: cards, records: records, xp: xp, dailyGoal: dailyGoal,
                            fontSize: fontSize, speechRate: speechRate, themeRaw: themeRaw,
                            glowOn: glowOn, streak: streak, lastActiveDay: lastActiveDay)
        if let data = try? JSONEncoder().encode(snap) {
            defaults.set(data, forKey: key)
        }
    }

    private struct Snapshot: Codable {
        var cards: [StudyCard]
        var records: [DailyRecord]
        var xp: Int
        var dailyGoal: Int
        var fontSize: Double
        var speechRate: Double
        var themeRaw: Int
        var glowOn: Bool
        var streak: Int
        var lastActiveDay: String
    }

    private func checkStreak() {
        let today = todayKey
        guard lastActiveDay != today else { return }
        if lastActiveDay.isEmpty {
            streak = 0
        } else if let last = dayNumber(lastActiveDay),
                  let now = dayNumber(today),
                  now - last == 1 {
            // 连续，保留 streak，学习时 +1
        } else if let last = dayNumber(lastActiveDay),
                  let now = dayNumber(today),
                  now - last > 1 {
            streak = 0
        }
    }

    private func dayNumber(_ s: String) -> Int? {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        guard let d = f.date(from: s) else { return nil }
        return Int(d.timeIntervalSince1970 / 86400)
    }

    // MARK: 业务操作

    func addCards(_ new: [StudyCard]) {
        cards.append(contentsOf: new)
        bumpXP(new.count * 2)
        touchActivity()
        save()
    }

    func markStudied(_ card: StudyCard) {
        guard let i = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[i].done = true
        bumpXP(5)
        bumpToday { $0.studied += 1 }
        touchActivity()
        save()
    }

    func markReviewed(_ card: StudyCard, remembered: Bool) {
        guard let i = cards.firstIndex(where: { $0.id == card.id }) else { return }
        if remembered {
            cards[i].reviewStage = min(cards[i].reviewStage + 1, 6)
            if cards[i].reviewStage >= 6 {
                cards[i].done = true
            }
            bumpXP(3)
        } else {
            cards[i].reviewStage = 0
            bumpXP(1)
        }
        cards[i].lastReview = Date()
        bumpToday { $0.reviewed += 1 }
        touchActivity()
        save()
    }

    func toggleFavorite(_ card: StudyCard) {
        guard let i = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[i].favorite.toggle()
        save()
    }

    func deleteCard(_ card: StudyCard) {
        cards.removeAll { $0.id == card.id }
        save()
    }

    func resetReview(_ card: StudyCard) {
        guard let i = cards.firstIndex(where: { $0.id == card.id }) else { return }
        cards[i].reviewStage = 0
        cards[i].done = false
        cards[i].lastReview = Date()
        save()
    }

    private func bumpToday(_ mutate: (inout DailyRecord) -> Void) {
        if let i = records.firstIndex(where: { $0.date == todayKey }) {
            mutate(&records[i])
        } else {
            var r = DailyRecord(date: todayKey)
            mutate(&r)
            records.append(r)
        }
        checkStreak()
        if lastActiveDay != todayKey {
            streak += 1
            lastActiveDay = todayKey
        }
    }

    private func bumpXP(_ n: Int) { xp += n }

    private func touchActivity() {
        if lastActiveDay != todayKey {
            if let last = dayNumber(lastActiveDay), let now = dayNumber(todayKey), now - last == 1 {
                streak += 1
            } else if !lastActiveDay.isEmpty {
                streak = 1
            } else {
                streak = 1
            }
            lastActiveDay = todayKey
        }
    }

    // MARK: 成就

    var achievements: [(String, String, Bool)] {
        [
            ("🌱", "初出茅庐", cards.count >= 1),
            ("📚", "学富五车", cards.count >= 50),
            ("🔥", "七日之约", streak >= 7),
            ("⭐", "收藏家", favoriteCards.count >= 10),
            ("🧠", "记忆大师", xp >= 500),
            ("🏆", "满分通关", cards.filter { $0.done }.count >= 20),
        ]
    }

    // MARK: 备份

    func backupText() -> String {
        let lines = cards.map { "【\($0.course)】\($0.title)\n\($0.content)" }
        let head = "背书帮手备份 \(todayKey) · 共\(cards.count)张卡片 · 等级\(level) · XP\(xp) · 连续打卡\(streak)天\n\n"
        return head + lines.joined(separator: "\n\n")
    }

    func importBackup(_ text: String) {
        let parsed = TextParser.parse(text)
        guard !parsed.isEmpty else { return }
        cards.append(contentsOf: parsed)
        save()
    }
}
