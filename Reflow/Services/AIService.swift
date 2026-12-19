import Foundation
import Observation

struct ReturnCardSuggestion {
    var whereIWas: String
    var nextStep: String
    var isOffline: Bool
}

struct ParsedQuickEntry {
    var kind: LedgerKind
    var category: LedgerCategory
    var minutes: Int
    var note: String
    var isOffline: Bool
}

enum AIServiceError: LocalizedError {
    case badResponse
    case server(String, status: Int)

    var isTransient: Bool {
        switch self {
        case .badResponse: false
        case .server(_, let status): [429, 500, 502, 503, 504].contains(status)
        }
    }

    var errorDescription: String? {
        switch self {
        case .badResponse: String(localized: "AI 回應格式無法解析，請稍後再試。")
        case .server(let message, _): message
        }
    }
}

/// AI 增強層：整理回歸卡、解析一句話記帳、產生回神小語與每週帳單。
/// Gemini API Key 由 App 內建（`BuiltInConfig`），第一次開啟即生效，使用者不需要手動輸入。
/// 內建 Key 尚未填入或呼叫失敗時，全部功能自動退回本機離線規則，App 仍可完整使用。
@MainActor
@Observable
final class AIService {
    private static let model = BuiltInConfig.geminiModel

    /// 內建 Gemini Key；空字串代表目前版本未內建，會使用離線規則。
    let apiKey: String
    let isBuiltIn: Bool

    var hasAPIKey: Bool { !apiKey.isEmpty }

    private var isEnglish: Bool {
        Locale.current.language.languageCode?.identifier == "en"
    }

    private var languageName: String { isEnglish ? "English" : "繁體中文" }

    init() {
        let forceOffline = ProcessInfo.processInfo.arguments.contains("-forceOfflineAI")
        apiKey = forceOffline ? "" : BuiltInConfig.geminiKey
        isBuiltIn = BuiltInConfig.hasGeminiKey && !forceOffline
    }

    // MARK: - 回歸卡

    func makeReturnCard(goal: String, rawText: String) async -> ReturnCardSuggestion {
        let goal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard hasAPIKey else {
            try? await Task.sleep(nanoseconds: 350_000_000)
            return Self.offlineReturnCard(goal: goal, rawText: text, isEnglish: isEnglish)
        }

        let system = """
        You turn messy work notes into a tiny re-entry card. \
        Reply ONLY with compact JSON: {"whereIWas":"...","nextStep":"..."}. \
        whereIWas = a short factual sentence about what has been done so far (max 32 characters). \
        nextStep = one concrete, tiny physical next action (max 32 characters). \
        Use \(languageName). No markdown, no extra keys.
        """
        let prompt = "Task goal: \(goal.isEmpty ? "(not set)" : goal)\nMy messy note: \(text.isEmpty ? "(empty — suggest a first tiny step from the goal)" : text)"
        do {
            let raw = try await request(system: system, prompt: prompt, maxTokens: 300, temperature: 0.4)
            if let parsed = Self.decodeJSON(raw, as: [String: String].self),
               let whereIWas = parsed["whereIWas"], let nextStep = parsed["nextStep"],
               !whereIWas.isEmpty, !nextStep.isEmpty {
                return ReturnCardSuggestion(whereIWas: whereIWas, nextStep: nextStep, isOffline: false)
            }
            return Self.offlineReturnCard(goal: goal, rawText: text, isEnglish: isEnglish)
        } catch {
            return Self.offlineReturnCard(goal: goal, rawText: text, isEnglish: isEnglish)
        }
    }

    private static func offlineReturnCard(goal: String, rawText: String, isEnglish: Bool) -> ReturnCardSuggestion {
        let separators = CharacterSet(charactersIn: "。.!?！？\n；;")
        let pieces = rawText
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        if pieces.count >= 2 {
            let whereIWas = pieces.dropLast().joined(separator: isEnglish ? ". " : "。")
            return ReturnCardSuggestion(whereIWas: whereIWas, nextStep: pieces.last!, isOffline: true)
        }

        if let single = pieces.first {
            let next = isEnglish ? "Open the file and do just the first 5 minutes." : "先打開檔案，只做 5 分鐘。"
            return ReturnCardSuggestion(whereIWas: single, nextStep: next, isOffline: true)
        }

        let whereIWas: String
        if goal.isEmpty {
            whereIWas = isEnglish ? "Not started yet — pick the smallest piece." : "還沒開始，先從最小的部分著手"
        } else {
            whereIWas = isEnglish ? "Goal: \(goal)" : "目標：\(goal)"
        }
        let nextStep = isEnglish ? "Write down the very first tiny step, then set a 5-minute timer." : "寫下最小的第一步，然後計時 5 分鐘。"
        return ReturnCardSuggestion(whereIWas: whereIWas, nextStep: nextStep, isOffline: true)
    }

    // MARK: - 一句話記帳

    func parseQuickEntry(_ text: String) async -> ParsedQuickEntry {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard hasAPIKey else {
            try? await Task.sleep(nanoseconds: 250_000_000)
            return Self.offlineParse(trimmed, isEnglish: isEnglish)
        }

        let categories = LedgerCategory.allCases.map(\.rawValue).joined(separator: ", ")
        let system = """
        You classify a short note about how someone spent or restored their attention into one ledger entry. \
        Reply ONLY with compact JSON: {"kind":"deposit"|"withdrawal","category":"...","minutes":number}. \
        Allowed categories: \(categories). \
        Use deposit for deepFocus, recovery, rest, walk, exercise, sleep, boredom; \
        withdrawal for interruption, shortVideo, taskSwitch, meeting, lateNight, other. \
        If minutes are not mentioned, choose a reasonable default between 5 and 30. \
        The note language is \(languageName), but category values must be the English identifiers above.
        """
        do {
            let raw = try await request(system: system, prompt: trimmed, maxTokens: 120, temperature: 0.1)
            struct Payload: Decodable {
                let kind: String
                let category: String
                let minutes: Int?
            }
            if let payload = Self.decodeJSON(raw, as: Payload.self),
               LedgerKind(rawValue: payload.kind.lowercased()) != nil,
               let category = LedgerCategory(rawValue: payload.category) {
                let fallbackMinutes = Self.offlineParse(trimmed, isEnglish: isEnglish).minutes
                let minutes = min(600, max(1, payload.minutes ?? fallbackMinutes))
                return ParsedQuickEntry(kind: category.kind, category: category, minutes: minutes, note: trimmed, isOffline: false)
            }
            return Self.offlineParse(trimmed, isEnglish: isEnglish)
        } catch {
            return Self.offlineParse(trimmed, isEnglish: isEnglish)
        }
    }

    private static func offlineParse(_ text: String, isEnglish: Bool) -> ParsedQuickEntry {
        let lower = text.lowercased()

        let minutes: Int = {
            if let regex = try? NSRegularExpression(pattern: "(\\d+)"),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let range = Range(match.range(at: 1), in: text),
               let value = Int(text[range]) {
                return min(600, max(1, value))
            }
            if lower.contains("half an hour") || text.contains("半小時") { return 30 }
            if lower.contains("an hour") || text.contains("一小時") { return 60 }
            return 15
        }()

        func containsAny(_ keywords: [String]) -> Bool {
            keywords.contains { lower.contains($0.lowercased()) || text.contains($0) }
        }

        let category: LedgerCategory
        if containsAny(["熬夜", "late night", "stayed up", "night owl", "失眠"]) {
            category = .lateNight
        } else if containsAny(["會議", "開會", "meeting", "standup"]) {
            category = .meeting
        } else if containsAny(["切換", "分心", "switch", "multitask", "多工", "被打斷"]) {
            category = .taskSwitch
        } else if containsAny(["instagram", "threads", "tiktok", "抖音", "reel", "shorts", "youtube", "facebook", "短影音", "滑手機", " ig", "ig ", "ig上", "ig 上", "滑 ig", "限動", "社群"]) {
            category = .shortVideo
        } else if containsAny(["散步", "walk", "走走"]) {
            category = .walk
        } else if containsAny(["運動", "exercise", "workout", "gym", "跑步", "run "]) {
            category = .exercise
        } else if containsAny(["午睡", "nap", "補眠", "sleep", "睡覺", "睡眠"]) {
            category = .sleep
        } else if containsAny(["發呆", "放空", "bored", "stare"]) {
            category = .boredom
        } else if containsAny(["休息", "rest", "break", "喘口氣"]) {
            category = .rest
        } else if containsAny(["專注", "focus", "deep work", "寫作", "讀書", "study"]) {
            category = .deepFocus
        } else {
            category = .other
        }

        return ParsedQuickEntry(kind: category.kind, category: category, minutes: minutes, note: text, isOffline: true)
    }

    // MARK: - 90 秒回神小語

    func reentryGuidance(goal: String, nextStep: String, reason: String) async -> (text: String, isOffline: Bool) {
        let step = nextStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hasAPIKey else {
            try? await Task.sleep(nanoseconds: 200_000_000)
            return (Self.offlineGuidance(nextStep: step, isEnglish: isEnglish), true)
        }

        let system = """
        You help someone return to a task after an interruption. \
        Reply with ONE calm, concrete instruction in \(languageName) to help them restart within the next 90 seconds. \
        Max 40 Chinese characters or 25 English words. No greeting, no markdown, no guilt, no medical claims. \
        Refer to the tiny next step when possible.
        """
        let prompt = "Goal: \(goal.isEmpty ? "(not set)" : goal)\nTiny next step: \(step.isEmpty ? "(not set)" : step)\nInterruption: \(reason)"
        do {
            let raw = try await request(system: system, prompt: prompt, maxTokens: 120, temperature: 0.5)
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                return (cleaned, false)
            }
            return (Self.offlineGuidance(nextStep: step, isEnglish: isEnglish), true)
        } catch {
            return (Self.offlineGuidance(nextStep: step, isEnglish: isEnglish), true)
        }
    }

    private static func offlineGuidance(nextStep: String, isEnglish: Bool) -> String {
        if nextStep.isEmpty {
            return isEnglish
                ? "You do not have to catch up. Breathe out slowly, reopen the file, and look at the last line."
                : "不用補進度。慢慢吐一口氣，把檔案打開，看最後一行就好。"
        }
        return isEnglish
            ? "No need to make up for lost time. Breathe out once, then only: \(nextStep)"
            : "不用把落後的補回來。先吐一口氣，然後只做這件事：\(nextStep)"
    }

    // MARK: - 每週帳單

    func weeklyStatement(stats: WeeklyStats) async -> (text: String, isOffline: Bool) {
        guard hasAPIKey else {
            try? await Task.sleep(nanoseconds: 400_000_000)
            return (Self.offlineStatement(stats: stats, isEnglish: isEnglish), true)
        }

        let payload: [String: Any] = [
            "days": stats.elapsedDays,
            "focus_minutes": stats.focusMinutes,
            "sessions": stats.sessionCount,
            "interruptions": stats.interruptionCount,
            "completed_reentries": stats.completedReentries,
            "avg_recovery_seconds": stats.avgRecoverySeconds,
            "deposit_points": stats.totalDeposits,
            "withdrawal_points": stats.totalWithdrawals,
            "balance": stats.balance,
            "top_withdrawal_category": stats.topWithdrawalName,
            "top_withdrawal_points": stats.topWithdrawalPoints,
            "top_deposit_category": stats.topDepositName,
            "top_deposit_points": stats.topDepositPoints,
            "top_interruption_reason": stats.topReasonName,
            "peak_interruption_block": stats.peakBlockName,
            "peak_interruption_count": stats.peakBlockCount
        ]

        let system = """
        You are a calm, practical attention analyst. \
        Write a short weekly attention statement in \(languageName) with three short parts: \
        (1) one sentence naming the clearest pattern from the numbers, \
        (2) the biggest leak and when it happens, \
        (3) exactly one small experiment to try next week. \
        No medical claims, no diagnosis, no hype, no markdown headers or bullets. \
        Max 150 Chinese characters or 100 English words. \
        Only use the aggregated statistics provided; never invent data. \
        Accuracy rules: when mentioning the interruption window or time block, copy the peak_interruption_block value exactly as given (for example "下午 12–18") — never translate it, reformat it, or convert it into another clock range. \
        Copy category and reason names exactly as given in the JSON.
        """
        let json = (try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let prompt = "Aggregated attention ledger statistics for the last \(stats.elapsedDays) days (JSON):\n\(json)"

        do {
            let raw = try await request(system: system, prompt: prompt, maxTokens: 420, temperature: 0.6)
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                return (cleaned, false)
            }
            return (Self.offlineStatement(stats: stats, isEnglish: isEnglish), true)
        } catch {
            return (Self.offlineStatement(stats: stats, isEnglish: isEnglish), true)
        }
    }

    static func offlineWeeklyText(stats: WeeklyStats) -> String {
        let isEnglish = Locale.current.language.languageCode?.identifier == "en"
        return offlineStatement(stats: stats, isEnglish: isEnglish)
    }

    private static func offlineStatement(stats: WeeklyStats, isEnglish: Bool) -> String {
        if stats.sessionCount == 0 && stats.interruptionCount == 0 && stats.totalDeposits == 0 && stats.totalWithdrawals == 0 {
            return isEnglish
                ? "There is not enough data this week yet. Finish one 15-minute focus session or log a single attention entry, and your weekly statement will start to take shape."
                : "這週還沒有足夠的紀錄。先完成一段 15 分鐘的專注，或隨手記一筆注意力收支，下週就能看到你的節奏。"
        }

        if isEnglish {
            var parts: [String] = []
            parts.append("This week you finished \(stats.sessionCount) focus sessions for \(stats.focusMinutes) minutes, ending with a balance of \(stats.balance >= 0 ? "+" : "")\(stats.balance) points.")
            if stats.interruptionCount > 0 {
                var line = "Your peak interruption window was \(stats.peakBlockName)"
                if !stats.topReasonName.isEmpty { line += " and the main trigger was \(stats.topReasonName)" }
                line += "; \(stats.interruptionCount) interruptions in total, \(stats.completedReentries) recovered"
                if stats.avgRecoverySeconds > 0 { line += ", taking about \(stats.avgRecoverySeconds) seconds on average" }
                line += "."
                parts.append(line)
            }
            if !stats.topWithdrawalName.isEmpty, stats.topWithdrawalPoints > 0 {
                parts.append("The biggest leak was \(stats.topWithdrawalName) at −\(stats.topWithdrawalPoints) points. Next week try one tiny experiment: during \(stats.peakBlockName), keep your phone out of reach and protect just 15 minutes.")
            } else if !stats.topDepositName.isEmpty {
                parts.append("The biggest deposit was \(stats.topDepositName) at +\(stats.topDepositPoints) points. Next week, place it before \(stats.peakBlockName) and see whether focus feels steadier.")
            } else {
                parts.append("Next week, start one 15-minute focus session at a fixed time and simply notice what happens.")
            }
            return parts.joined(separator: "\n")
        }

        var parts: [String] = []
        parts.append("這週你完成了 \(stats.sessionCount) 段專注，累積 \(stats.focusMinutes) 分鐘，扣除支出後結餘 \(stats.balance >= 0 ? "+" : "")\(stats.balance) 點。")
        if stats.interruptionCount > 0 {
            var line = "最常被打斷的時段是「\(stats.peakBlockName)」"
            if !stats.topReasonName.isEmpty { line += "，主因是「\(stats.topReasonName)」" }
            line += "；共中斷 \(stats.interruptionCount) 次，成功回神 \(stats.completedReentries) 次"
            if stats.avgRecoverySeconds > 0 { line += "，平均花 \(stats.avgRecoverySeconds) 秒" }
            line += "。"
            parts.append(line)
        }
        if !stats.topWithdrawalName.isEmpty, stats.topWithdrawalPoints > 0 {
            parts.append("最大的支出是「\(stats.topWithdrawalName)」，共 −\(stats.topWithdrawalPoints) 點。下週先試一個小實驗：在「\(stats.peakBlockName)」把手機放遠一點，只保護 15 分鐘。")
        } else if !stats.topDepositName.isEmpty, stats.topDepositPoints > 0 {
            parts.append("最大的收入是「\(stats.topDepositName)」，共 +\(stats.topDepositPoints) 點。下週試著把它安排在「\(stats.peakBlockName)」之前，觀察專注是否更穩。")
        } else {
            parts.append("下週試著在固定時段開始一段 15 分鐘專注，先觀察，不急著調整。")
        }
        return parts.joined(separator: "\n")
    }

    // MARK: - Gemini REST

    /// Gemini 偶爾會回 503（模型忙碌）或 429（短時間太多請求），
    /// 先短暫等待再試，最多三次；仍失敗才交給離線規則。
    private func request(system: String, prompt: String, maxTokens: Int, temperature: Double) async throws -> String {
        let backoff: [UInt64] = [0, 700_000_000, 1_500_000_000]
        var lastError: Error = AIServiceError.badResponse
        for (index, delay) in backoff.enumerated() {
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            do {
                return try await requestOnce(system: system, prompt: prompt, maxTokens: maxTokens, temperature: temperature)
            } catch let error as AIServiceError {
                lastError = error
                guard error.isTransient, index < backoff.count - 1 else { throw error }
            } catch let error as URLError where error.code != .cancelled {
                lastError = error
                guard index < backoff.count - 1 else { throw error }
            }
        }
        throw lastError
    }

    private func requestOnce(system: String, prompt: String, maxTokens: Int, temperature: Double) async throws -> String {
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(Self.model):generateContent") else {
            throw AIServiceError.badResponse
        }

        let payload: [String: Any] = [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": ["temperature": temperature, "maxOutputTokens": maxTokens]
        ]

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = 20
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse else { throw AIServiceError.badResponse }

        guard http.statusCode == 200 else {
            let message: String
            if let error = try? JSONDecoder().decode(GeminiErrorEnvelope.self, from: data) {
                message = error.error.message
            } else {
                message = String(localized: "AI 服務暫時無法使用，請稍後再試。")
            }
            throw AIServiceError.server(message, status: http.statusCode)
        }

        guard let decoded = try? JSONDecoder().decode(GeminiEnvelope.self, from: data),
              let text = decoded.candidates.first?.content.parts.compactMap(\.text).joined(),
              !text.isEmpty else {
            throw AIServiceError.badResponse
        }
        return text
    }

    private static func decodeJSON<T: Decodable>(_ raw: String, as type: T.Type) -> T? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") {
            text = String(text[start...end])
        }
        return try? JSONDecoder().decode(T.self, from: Data(text.utf8))
    }
}

private struct GeminiEnvelope: Decodable {
    struct Candidate: Decodable {
        struct Content: Decodable {
            struct Part: Decodable { let text: String? }
            let parts: [Part]
        }
        let content: Content
    }
    let candidates: [Candidate]
}

private struct GeminiErrorEnvelope: Decodable {
    struct APIError: Decodable { let message: String }
    let error: APIError
}
