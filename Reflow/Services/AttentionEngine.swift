import Foundation

/// 注意力點數規則：簡單、透明、可調整，不是臨床指標。
enum AttentionRules {
    static let recoveryDepositPoints = 15

    /// 中斷損失：每 30 秒 1 點，最少 2 點。
    static func interruptionLossPoints(recoverySeconds: Int) -> Int {
        max(2, Int(ceil(Double(max(0, recoverySeconds)) / 30.0)))
    }

    /// 手動快速記帳：每分鐘 1 點，最少 1 點。
    static func quickPoints(minutes: Int) -> Int {
        max(1, minutes)
    }
}

enum TimeBlock: Int, CaseIterable, Identifiable {
    case lateNight = 0
    case morning
    case afternoon
    case evening

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .lateNight: String(localized: "凌晨 0–6")
        case .morning: String(localized: "上午 6–12")
        case .afternoon: String(localized: "下午 12–18")
        case .evening: String(localized: "晚上 18–24")
        }
    }

    var shortName: String {
        switch self {
        case .lateNight: String(localized: "凌晨")
        case .morning: String(localized: "上午")
        case .afternoon: String(localized: "下午")
        case .evening: String(localized: "晚上")
        }
    }

    static func block(for date: Date, calendar: Calendar = .current) -> TimeBlock {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 0..<6: return .lateNight
        case 6..<12: return .morning
        case 12..<18: return .afternoon
        default: return .evening
        }
    }
}

struct DayBalance: Identifiable {
    let id = UUID()
    let date: Date
    var deposits: Int
    var withdrawals: Int
    var balance: Int { deposits - withdrawals }
}

/// 專注熱度圖的一格。
struct HeatCell: Identifiable {
    let date: Date
    let minutes: Int
    let isFuture: Bool

    var id: Date { date }

    /// 0 = 沒有專注，1–4 = 越深的顏色。
    var level: Int {
        if isFuture { return -1 }
        switch minutes {
        case ..<1: return 0
        case 1...15: return 1
        case 16...30: return 2
        case 31...60: return 3
        default: return 4
        }
    }
}

/// 專注熱度圖的一週（一直欄）。
struct HeatWeek: Identifiable {
    let id: Date
    let days: [HeatCell]
}

struct WeeklyStats {
    var elapsedDays = 7
    var focusMinutes = 0
    var sessionCount = 0
    var interruptionCount = 0
    var completedReentries = 0
    var avgRecoverySeconds = 0
    var totalDeposits = 0
    var totalWithdrawals = 0
    var balance = 0
    var topWithdrawalName = ""
    var topWithdrawalPoints = 0
    var topDepositName = ""
    var topDepositPoints = 0
    var topReasonName = ""
    var topReasonCount = 0
    var peakBlockName = ""
    var peakBlockCount = 0
    var blockCounts: [Int] = [0, 0, 0, 0]

    var recoveryRatePercent: Int {
        guard interruptionCount > 0 else { return 0 }
        return Int((Double(completedReentries) / Double(interruptionCount) * 100).rounded())
    }
}

enum StatsBuilder {
    static func entries(_ entries: [LedgerEntry], on day: Date, calendar: Calendar = .current) -> [LedgerEntry] {
        entries.filter { calendar.isDate($0.timestamp, inSameDayAs: day) }
    }

    static func totals(_ entries: [LedgerEntry]) -> (deposits: Int, withdrawals: Int, balance: Int) {
        let deposits = entries.filter { $0.kind == .deposit }.reduce(0) { $0 + $1.points }
        let withdrawals = entries.filter { $0.kind == .withdrawal }.reduce(0) { $0 + $1.points }
        return (deposits, withdrawals, deposits - withdrawals)
    }

    /// 取得以 endDate 為最後一天的連續 days 天結餘。
    static func dayBalances(entries: [LedgerEntry], days: Int, endingAt endDate: Date = Date(), calendar: Calendar = .current) -> [DayBalance] {
        let end = calendar.startOfDay(for: endDate)
        return (0..<days).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: end) ?? end
            let items = entries.filter { calendar.isDate($0.timestamp, inSameDayAs: day) }
            let totals = totals(items)
            return DayBalance(date: day, deposits: totals.deposits, withdrawals: totals.withdrawals)
        }
    }

    /// 每一天（以 startedAt 的日曆日為準）的累積專注分鐘，只計已完成或提前結束的 session。
    static func focusMinutesByDay(
        sessions: [FocusSession],
        calendar: Calendar = .current
    ) -> [Date: Int] {
        var result: [Date: Int] = [:]
        for session in sessions where session.status != .active {
            let day = calendar.startOfDay(for: session.startedAt)
            result[day, default: 0] += session.focusMinutes
        }
        return result
    }

    /// 連續專注天數：從今天（今天還沒有紀錄時從昨天）往回算，每天至少 1 分鐘。
    static func currentStreak(
        sessions: [FocusSession],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let minutesByDay = focusMinutesByDay(sessions: sessions, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        var cursor = today
        if (minutesByDay[today] ?? 0) <= 0 {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
            cursor = yesterday
        }
        var streak = 0
        while (minutesByDay[cursor] ?? 0) > 0 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }

    /// 專注熱度圖：每週一直欄、週一到週日七格，共 `weeks` 週，最後一週是目前這一週。
    static func heatWeeks(
        sessions: [FocusSession],
        weeks: Int = 13,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [HeatWeek] {
        let minutesByDay = focusMinutesByDay(sessions: sessions, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let weekday = calendar.component(.weekday, from: today) // 1 = Sunday ... 7 = Saturday
        let daysSinceMonday = weekday == 1 ? 6 : weekday - 1
        guard let currentWeekStart = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today),
              let gridStart = calendar.date(byAdding: .day, value: -(weeks - 1) * 7, to: currentWeekStart) else {
            return []
        }

        var result: [HeatWeek] = []
        for weekIndex in 0..<weeks {
            guard let weekStart = calendar.date(byAdding: .day, value: weekIndex * 7, to: gridStart) else { continue }
            var days: [HeatCell] = []
            for dayIndex in 0..<7 {
                guard let date = calendar.date(byAdding: .day, value: dayIndex, to: weekStart) else { continue }
                let day = calendar.startOfDay(for: date)
                days.append(
                    HeatCell(
                        date: day,
                        minutes: minutesByDay[day] ?? 0,
                        isFuture: day > today
                    )
                )
            }
            result.append(HeatWeek(id: weekStart, days: days))
        }
        return result
    }

    static func weekStart(now: Date = Date(), calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: -6, to: today) ?? today
    }

    static func weeklyStats(
        sessions: [FocusSession],
        entries: [LedgerEntry],
        now: Date = Date(),
        calendar: Calendar = .current,
        days: Int = 7
    ) -> WeeklyStats {
        var stats = WeeklyStats()
        stats.elapsedDays = days

        let start = weekStart(now: now, calendar: calendar)
        let recentSessions = sessions.filter { session in
            session.status != .active && (session.endedAt ?? session.startedAt) >= start
        }
        let recentEntries = entries.filter { $0.timestamp >= start }

        stats.sessionCount = recentSessions.count
        stats.focusMinutes = recentSessions.reduce(0) { $0 + $1.focusMinutes }

        let interruptions = recentSessions.flatMap(\.interruptions)
        stats.interruptionCount = interruptions.count
        stats.completedReentries = interruptions.filter { $0.reentryCompleted }.count

        let recoveries = interruptions.filter { $0.reentryCompleted && $0.recoverySeconds > 0 }.map(\.recoverySeconds)
        stats.avgRecoverySeconds = recoveries.isEmpty ? 0 : Int((Double(recoveries.reduce(0, +)) / Double(recoveries.count)).rounded())

        let totals = totals(recentEntries)
        stats.totalDeposits = totals.deposits
        stats.totalWithdrawals = totals.withdrawals
        stats.balance = totals.balance

        // 最大支出分類
        let withdrawals = recentEntries.filter { $0.kind == .withdrawal }
        let withdrawalGroups = Dictionary(grouping: withdrawals, by: \.category)
        if let top = withdrawalGroups.max(by: { $0.value.reduce(0) { $0 + $1.points } < $1.value.reduce(0) { $0 + $1.points } }) {
            stats.topWithdrawalName = top.key.displayName
            stats.topWithdrawalPoints = top.value.reduce(0) { $0 + $1.points }
        }

        // 最大收入分類
        let deposits = recentEntries.filter { $0.kind == .deposit }
        let depositGroups = Dictionary(grouping: deposits, by: \.category)
        if let top = depositGroups.max(by: { $0.value.reduce(0) { $0 + $1.points } < $1.value.reduce(0) { $0 + $1.points } }) {
            stats.topDepositName = top.key.displayName
            stats.topDepositPoints = top.value.reduce(0) { $0 + $1.points }
        }

        // 最常見中斷原因
        let reasonGroups = Dictionary(grouping: interruptions, by: \.reason)
        if let topReason = reasonGroups.max(by: { $0.value.count < $1.value.count }) {
            stats.topReasonName = topReason.key.displayName
            stats.topReasonCount = topReason.value.count
        }

        // 中斷時段分布
        var blockCounts = [TimeBlock: Int]()
        for item in interruptions {
            blockCounts[TimeBlock.block(for: item.startedAt, calendar: calendar), default: 0] += 1
        }
        stats.blockCounts = TimeBlock.allCases.map { blockCounts[$0] ?? 0 }
        if let peak = blockCounts.max(by: { $0.value < $1.value }) {
            stats.peakBlockName = peak.key.displayName
            stats.peakBlockCount = peak.value
        }

        return stats
    }
}
