import Foundation
import SwiftData

// MARK: - Enums

enum LedgerKind: String, Codable, CaseIterable, Identifiable {
    case deposit
    case withdrawal

    var id: String { rawValue }
    var sign: Int { self == .deposit ? 1 : -1 }
}

enum LedgerCategory: String, Codable, CaseIterable, Identifiable {
    // 存入
    case deepFocus
    case recovery
    case rest
    case walk
    case exercise
    case sleep
    case boredom
    // 支出
    case interruption
    case shortVideo
    case taskSwitch
    case meeting
    case lateNight
    case other

    var id: String { rawValue }

    var kind: LedgerKind {
        switch self {
        case .deepFocus, .recovery, .rest, .walk, .exercise, .sleep, .boredom:
            return .deposit
        case .interruption, .shortVideo, .taskSwitch, .meeting, .lateNight, .other:
            return .withdrawal
        }
    }
}

enum EntrySource: String, Codable {
    case session
    case recovery
    case manual
    case parsed
}

enum InterruptionReason: String, Codable, CaseIterable, Identifiable {
    case notification
    case phoneCall
    case someone
    case selfScroll
    case other

    var id: String { rawValue }
}

enum SessionStatus: String, Codable {
    case active
    case completed
    case endedEarly
}

// MARK: - SwiftData models

@Model
final class AppUser {
    @Attribute(.unique) var email: String
    var displayName: String
    var passwordHash: String
    var salt: String
    var createdAt: Date

    init(email: String, displayName: String, passwordHash: String, salt: String, createdAt: Date = Date()) {
        self.email = email
        self.displayName = displayName
        self.passwordHash = passwordHash
        self.salt = salt
        self.createdAt = createdAt
    }
}

/// 今日任務：可以綁定一段專注 session，完成後累積專注分鐘。
@Model
final class FocusTask {
    var id: UUID = UUID()
    var ownerEmail: String = ""
    var title: String = ""
    var createdAt: Date = Date()
    var isDone: Bool = false
    var doneAt: Date?
    var focusedMinutes: Int = 0

    init(
        ownerEmail: String,
        title: String,
        createdAt: Date = Date(),
        isDone: Bool = false,
        doneAt: Date? = nil,
        focusedMinutes: Int = 0
    ) {
        self.ownerEmail = ownerEmail
        self.title = title
        self.createdAt = createdAt
        self.isDone = isDone
        self.doneAt = doneAt
        self.focusedMinutes = focusedMinutes
    }
}

/// 一段專注 session，同時保存「回歸卡」與所有中斷紀錄。
@Model
final class FocusSession {
    var id: UUID = UUID()
    var ownerEmail: String = ""
    var goal: String = ""
    var whereIWas: String = ""
    var nextStep: String = ""
    var plannedMinutes: Int = 25
    var startedAt: Date = Date()
    var endedAt: Date?
    var statusRaw: String = SessionStatus.active.rawValue
    var focusMinutes: Int = 0
    var pointsEarned: Int = 0
    var cardFromAI: Bool = false
    /// 這次專注綁定的今日任務（選填）。
    var taskID: UUID?

    @Relationship(deleteRule: .cascade, inverse: \Interruption.session)
    var interruptions: [Interruption] = []

    var status: SessionStatus {
        get { SessionStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    init(
        ownerEmail: String,
        goal: String,
        whereIWas: String,
        nextStep: String,
        plannedMinutes: Int,
        startedAt: Date = Date(),
        cardFromAI: Bool = false,
        taskID: UUID? = nil
    ) {
        self.ownerEmail = ownerEmail
        self.goal = goal
        self.whereIWas = whereIWas
        self.nextStep = nextStep
        self.plannedMinutes = plannedMinutes
        self.startedAt = startedAt
        self.cardFromAI = cardFromAI
        self.taskID = taskID
    }

    /// 扣掉中斷時間後，真正專注的秒數。中斷期間不計時，等於自動暫停。
    func focusedSeconds(at now: Date) -> TimeInterval {
        let end = endedAt ?? now
        var total = end.timeIntervalSince(startedAt)
        for item in interruptions {
            let endOfPause = item.resumedAt ?? now
            if endOfPause > item.startedAt {
                total -= endOfPause.timeIntervalSince(item.startedAt)
            }
        }
        return max(0, total)
    }

    var completedInterruptions: [Interruption] {
        interruptions.filter { $0.reentryCompleted }
    }
}

/// 一次中斷，以及中斷後花了多久回神。
@Model
final class Interruption {
    var id: UUID = UUID()
    var reasonRaw: String = InterruptionReason.other.rawValue
    var note: String = ""
    var startedAt: Date = Date()
    var resumedAt: Date?
    var recoverySeconds: Int = 0
    var reentryCompleted: Bool = false
    var pointsDelta: Int = 0
    var session: FocusSession?

    var reason: InterruptionReason {
        get { InterruptionReason(rawValue: reasonRaw) ?? .other }
        set { reasonRaw = newValue.rawValue }
    }

    init(reason: InterruptionReason, note: String = "", startedAt: Date = Date()) {
        self.reasonRaw = reason.rawValue
        self.note = note
        self.startedAt = startedAt
    }
}

/// 注意力帳本的一筆收入或支出。
@Model
final class LedgerEntry {
    var id: UUID = UUID()
    var ownerEmail: String = ""
    var kindRaw: String = LedgerKind.deposit.rawValue
    var categoryRaw: String = LedgerCategory.rest.rawValue
    var points: Int = 0
    var minutes: Int = 0
    var note: String = ""
    var timestamp: Date = Date()
    var sourceRaw: String = EntrySource.manual.rawValue
    var sessionID: UUID?

    var kind: LedgerKind {
        get { LedgerKind(rawValue: kindRaw) ?? .deposit }
        set { kindRaw = newValue.rawValue }
    }

    var category: LedgerCategory {
        get { LedgerCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var source: EntrySource {
        get { EntrySource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    var signedPoints: Int { kind.sign * points }

    init(
        ownerEmail: String,
        kind: LedgerKind,
        category: LedgerCategory,
        points: Int,
        minutes: Int,
        note: String = "",
        timestamp: Date = Date(),
        source: EntrySource = .manual,
        sessionID: UUID? = nil
    ) {
        self.ownerEmail = ownerEmail
        self.kindRaw = kind.rawValue
        self.categoryRaw = category.rawValue
        self.points = points
        self.minutes = minutes
        self.note = note
        self.timestamp = timestamp
        self.sourceRaw = source.rawValue
        self.sessionID = sessionID
    }
}

/// 每週 AI 帳單（沒有 API Key 時為離線分析）。
@Model
final class WeeklyReport {
    var id: UUID = UUID()
    var ownerEmail: String = ""
    var weekStart: Date = Date()
    var generatedAt: Date = Date()
    var text: String = ""
    var isOffline: Bool = true
    var focusMinutes: Int = 0
    var interruptionCount: Int = 0
    var avgRecoverySeconds: Int = 0

    init(
        ownerEmail: String,
        weekStart: Date,
        generatedAt: Date = Date(),
        text: String,
        isOffline: Bool,
        focusMinutes: Int,
        interruptionCount: Int,
        avgRecoverySeconds: Int
    ) {
        self.ownerEmail = ownerEmail
        self.weekStart = weekStart
        self.generatedAt = generatedAt
        self.text = text
        self.isOffline = isOffline
        self.focusMinutes = focusMinutes
        self.interruptionCount = interruptionCount
        self.avgRecoverySeconds = avgRecoverySeconds
    }
}
