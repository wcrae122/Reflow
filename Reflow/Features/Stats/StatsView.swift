import Charts
import SwiftData
import SwiftUI
import TipKit

/// 「統計」：先看總覽（今日／本週、專注長條圖、熱度圖、AI 每週帳單、中斷原因），
/// 需要看細節時再切到「帳本」記一筆或回顧每天的收支。
struct StatsView: View {
    let ownerEmail: String

    @Environment(\.modelContext) private var context
    @Environment(AIService.self) private var ai
    @Query private var entries: [LedgerEntry]
    @Query private var sessions: [FocusSession]
    @Query private var reports: [WeeklyReport]

    @State private var section: Section
    @State private var range: FocusRange = .week
    @State private var isGenerating = false
    @State private var quickAddRequest: QuickAddRequest?
    @State private var didHandleLaunchArguments = false
    @State private var scrollNonce = 0

    enum Section: String, CaseIterable, Identifiable {
        case overview
        case ledger

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .overview: "總覽"
            case .ledger: "帳本"
            }
        }
    }

    init(ownerEmail: String) {
        self.ownerEmail = ownerEmail
        let email = ownerEmail
        _entries = Query(
            filter: #Predicate<LedgerEntry> { $0.ownerEmail == email },
            sort: [SortDescriptor(\LedgerEntry.timestamp, order: .reverse)]
        )
        _sessions = Query(
            filter: #Predicate<FocusSession> { $0.ownerEmail == email },
            sort: [SortDescriptor(\FocusSession.startedAt, order: .reverse)]
        )
        _reports = Query(
            filter: #Predicate<WeeklyReport> { $0.ownerEmail == email },
            sort: [SortDescriptor(\WeeklyReport.generatedAt, order: .reverse)]
        )
        let requested = UserDefaults.standard.string(forKey: "statsSection") ?? "overview"
        _section = State(initialValue: requested == "ledger" ? .ledger : .overview)
    }

    // MARK: - Derived data

    private var finishedSessions: [FocusSession] {
        sessions.filter { $0.status != .active }
    }

    private var todaySessions: [FocusSession] {
        let calendar = Calendar.current
        return finishedSessions.filter { calendar.isDateInToday($0.startedAt) }
    }

    private var todayMinutes: Int {
        todaySessions.reduce(0) { $0 + $1.focusMinutes }
    }

    private var weekStats: WeeklyStats {
        StatsBuilder.weeklyStats(sessions: sessions, entries: entries, now: Date())
    }

    private var streak: Int {
        StatsBuilder.currentStreak(sessions: sessions)
    }

    private var latestReport: WeeklyReport? {
        reports.first
    }

    private var reportButtonTitle: LocalizedStringKey {
        if isGenerating { return "正在整理這週的節奏…" }
        return latestReport == nil ? "產生這週帳單" : "重新產生這週帳單"
    }

    private var reasonCounts: [ReasonCount] {
        let cutoff = StatsBuilder.weekStart(now: Date())
        let recent = finishedSessions
            .filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
            .flatMap(\.interruptions)
        let grouped = Dictionary(grouping: recent, by: \.reason)
        return grouped
            .map { ReasonCount(reason: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                lhs.count == rhs.count ? lhs.reason.rawValue < rhs.reason.rawValue : lhs.count > rhs.count
            }
    }

    private var recentInterruptionTotal: Int {
        reasonCounts.reduce(0) { $0 + $1.count }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            PageHeader(
                                "統計",
                                subtitle: section == .overview
                                    ? "先看今天的累積，再看這週的節奏；需要時再往下看細節。"
                                    : "今天結餘多少？記一筆，讓注意力流向看得見。"
                            )

                            Picker("統計內容", selection: $section) {
                                ForEach(Section.allCases) { item in
                                    Text(item.title).tag(item)
                                }
                            }
                            .pickerStyle(.segmented)
                            .id("top")

                            if section == .overview {
                                overviewContent
                                    .transition(.opacity)
                            } else {
                                LedgerPanel(ownerEmail: ownerEmail, quickAddRequest: $quickAddRequest)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 36)
                    }
                    .scrollIndicators(.hidden)
                    .animation(.easeInOut(duration: 0.2), value: section)
                    .task(id: scrollNonce) {
                        guard scrollNonce > 0,
                              let anchor = UserDefaults.standard.string(forKey: "scrollTo"),
                              ["summary", "chart", "heatmap", "report", "reasons"].contains(anchor) else { return }
                        try? await Task.sleep(for: .milliseconds(450))
                        withAnimation(.easeInOut(duration: 0.3)) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $quickAddRequest) { request in
                QuickAddSheet(
                    ownerEmail: ownerEmail,
                    initialText: request.text,
                    initialMode: request.mode
                )
            }
            .task {
                handleLaunchArguments()
            }
            .task(id: entries.count) {
                ReflowTips.hasAnyEntry = !entries.isEmpty
            }
            .task(id: reports.count) {
                ReflowTips.hasWeeklyReport = !reports.isEmpty
            }
            .task(id: finishedSessions.count) {
                ReflowTips.hasCompletedSession = !finishedSessions.isEmpty
            }
        }
    }

    // MARK: - Overview

    @ViewBuilder
    private var overviewContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            summaryCard.id("summary")
            focusChartCard.id("chart")
            heatmapCard.id("heatmap")
            statementCard.id("report")
            if !reasonCounts.isEmpty {
                reasonCard.id("reasons")
            }
        }
    }

    private var summaryCard: some View {
        let stats = weekStats
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("今日專注")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(verbatim: "\(todayMinutes)")
                            .font(.system(size: 48, weight: .bold).monospacedDigit())
                            .foregroundStyle(Palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("分鐘")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                Spacer(minLength: 8)
                if streak > 0 {
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("連續 \(streak) 天")
                            .font(.system(size: 14, weight: .bold).monospacedDigit())
                    }
                    .foregroundStyle(Palette.gold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Palette.goldSoft))
                    .fixedSize()
                    .padding(.top, 4)
                }
            }

            Divider().overlay(Palette.stroke)

            HStack(spacing: 0) {
                summaryMetric(title: "本週專注", value: "\(stats.focusMinutes)", unit: "分鐘")
                summaryMetric(title: "本週完成", value: "\(stats.sessionCount)", unit: "段")
                summaryMetric(title: "今日完成", value: "\(todaySessions.count)", unit: "段")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 20, corner: 22)
    }

    private func summaryMetric(title: LocalizedStringKey, value: String, unit: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: value)
                    .font(.system(size: 22, weight: .bold).monospacedDigit())
                    .foregroundStyle(Palette.textPrimary)
                Text(unit)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Focus chart

    private var focusChartCard: some View {
        let buckets = makeBuckets(for: range)
        let total = buckets.reduce(0) { $0 + $1.minutes }
        let maxMinutes = buckets.map(\.minutes).max() ?? 0
        let yMax = max(10, Int(ceil(Double(maxMinutes) / 5.0)) * 5)

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("專注時間", systemImage: "chart.bar.fill")
                Spacer()
                Text("共 \(total) 分鐘")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.textSecondary)
            }

            HStack(spacing: 6) {
                ForEach(FocusRange.allCases) { item in
                    let selected = range == item
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { range = item }
                    } label: {
                        Text(item.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(selected ? Palette.accentSoft : Palette.surfaceMuted)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            if total == 0 {
                VStack(spacing: 8) {
                    Image(systemName: "chart.bar")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                    Text("這段期間還沒有專注紀錄")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                    Text("完成一段專注後，長條就會從這裡長出來。")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 176)
            } else {
                Chart(buckets) { bucket in
                    BarMark(
                        x: .value("期間", bucket.label),
                        y: .value("分鐘", bucket.minutes)
                    )
                    .foregroundStyle(bucket.isCurrent ? Palette.accent : Palette.accent.opacity(0.38))
                    .cornerRadius(5)
                }
                .chartYScale(domain: 0...yMax)
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) {
                        AxisGridLine()
                            .foregroundStyle(Palette.stroke)
                        AxisValueLabel()
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Palette.textTertiary)
                    }
                }
                .chartXAxis {
                    AxisMarks {
                        AxisValueLabel()
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Palette.textSecondary)
                    }
                }
                .frame(height: 190)
                .accessibilityLabel(Text("專注時間長條圖"))
            }

            Text(rangeCaption)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, corner: 22)
    }

    private var rangeCaption: LocalizedStringKey {
        switch range {
        case .week: "近 7 天，每天一段長條。深色是目前這一天。"
        case .fourWeeks: "近 4 週，每週加總一次。"
        case .halfYear: "近 6 個月，每個月加總一次。"
        case .year: "近 12 個月，每個月加總一次。"
        }
    }

    /// 依 D／W／M／Y 四種尺度，把已完成或提前結束的專注分鐘加總成分桶。
    private func makeBuckets(for range: FocusRange) -> [FocusBucket] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let finished = finishedSessions

        switch range {
        case .week:
            return (0..<7).reversed().compactMap { offset in
                guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
                let minutes = finished
                    .filter { calendar.isDate($0.startedAt, inSameDayAs: day) }
                    .reduce(0) { $0 + $1.focusMinutes }
                return FocusBucket(
                    label: day.formatted(.dateTime.weekday(.abbreviated)),
                    minutes: minutes,
                    isCurrent: offset == 0
                )
            }

        case .fourWeeks:
            return (0..<4).reversed().compactMap { index in
                guard let endExclusive = calendar.date(byAdding: .day, value: -index * 7 + 1, to: today),
                      let start = calendar.date(byAdding: .day, value: -(index * 7 + 6), to: today) else { return nil }
                let minutes = finished
                    .filter { $0.startedAt >= start && $0.startedAt < endExclusive }
                    .reduce(0) { $0 + $1.focusMinutes }
                return FocusBucket(
                    label: index == 0 ? String(localized: "本週") : start.formatted(.dateTime.month().day()),
                    minutes: minutes,
                    isCurrent: index == 0
                )
            }

        case .halfYear, .year:
            let count = range == .halfYear ? 6 : 12
            guard let currentMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) else {
                return []
            }
            return (0..<count).reversed().compactMap { offset in
                guard let month = calendar.date(byAdding: .month, value: -offset, to: currentMonth) else { return nil }
                let parts = calendar.dateComponents([.year, .month], from: month)
                let minutes = finished
                    .filter { session in
                        let sessionParts = calendar.dateComponents([.year, .month], from: session.startedAt)
                        return sessionParts.year == parts.year && sessionParts.month == parts.month
                    }
                    .reduce(0) { $0 + $1.focusMinutes }
                return FocusBucket(
                    label: month.formatted(.dateTime.month(.abbreviated)),
                    minutes: minutes,
                    isCurrent: offset == 0
                )
            }
        }
    }

    // MARK: - Heatmap

    private var heatmapCard: some View {
        let weeks = StatsBuilder.heatWeeks(sessions: sessions, weeks: 12)
        let symbols = weekdaySymbols

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("專注熱度", systemImage: "square.grid.3x3.fill")
                Spacer()
                Text("近 12 週")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
            }

            HStack(alignment: .top, spacing: 6) {
                VStack(spacing: 5) {
                    ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                        Text(verbatim: symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Palette.textTertiary)
                            .frame(width: 14, height: 17)
                    }
                }

                HStack(alignment: .top, spacing: 5) {
                    ForEach(weeks) { week in
                        VStack(spacing: 5) {
                            ForEach(week.days) { day in
                                heatCell(day)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                if streak > 0 {
                    Label("連續 \(streak) 天", systemImage: "flame.fill")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundStyle(Palette.gold)
                } else {
                    Text("每一格是一天，顏色越深專注越久。")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 6)
                HStack(spacing: 3) {
                    Text("少")
                    ForEach(0...4, id: \.self) { level in
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(heatColor(level: level))
                            .frame(width: 10, height: 10)
                    }
                    Text("多")
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
                .fixedSize()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, corner: 22)
    }

    private var weekdaySymbols: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        guard let first = symbols.first else { return [] }
        return Array(symbols.dropFirst()) + [first]
    }

    private func heatCell(_ cell: HeatCell) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(heatColor(level: cell.level))
            .frame(width: 17, height: 17)
            .accessibilityLabel(Text("\(cell.date.formatted(.dateTime.month().day()))：\(cell.minutes) 分鐘"))
    }

    private func heatColor(level: Int) -> Color {
        switch level {
        case -1: Palette.surfaceMuted.opacity(0.35)
        case 0: Palette.surfaceMuted
        case 1: Palette.accent.opacity(0.25)
        case 2: Palette.accent.opacity(0.48)
        case 3: Palette.accent.opacity(0.72)
        default: Palette.accent
        }
    }

    // MARK: - Weekly AI statement

    private var statementCard: some View {
        let latest = latestReport
        let showTip = !finishedSessions.isEmpty && latest == nil && !isGenerating

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                CardTitle("每週注意力帳單", systemImage: "doc.text.fill")
                Spacer(minLength: 6)
                if let latest {
                    PillLabel(
                        text: latest.isOffline ? "離線規則" : "Gemini",
                        tint: latest.isOffline ? Palette.textSecondary : Palette.accent
                    )
                }
            }

            Text("用一段白話總結這週的專注、中斷與收支，並給下週一個小實驗。")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let latest {
                VStack(alignment: .leading, spacing: 9) {
                    Text(latest.text)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("產生於 \(latest.generatedAt.formatted(.dateTime.month().day().hour().minute())) · 依近 7 天資料")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Palette.surfaceMuted)
                )
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Palette.accent)
                        .padding(.top, 1)
                    Text(finishedSessions.isEmpty
                         ? "先完成一段專注，或到「帳本」記一筆，這裡就能幫你整理這週的節奏。"
                         : "準備好了就按下面，Gemini 會根據目前資料產生一份帳單，並保存在這台裝置。")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                generateReport()
            } label: {
                HStack(spacing: 8) {
                    if isGenerating {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Palette.onAccent)
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(reportButtonTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isGenerating)
            .popoverTip(showTip ? WeeklyReportTip() : nil, arrowEdge: .top)

            Text("未產生新帳單時，會自動退回離線規則；全部功能都能離線使用。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, corner: 22)
    }

    // MARK: - Interruption reasons

    private var reasonCard: some View {
        let counts = reasonCounts
        let maxCount = max(1, counts.map(\.count).max() ?? 0)
        let top = counts.first

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                CardTitle("中斷原因", systemImage: "bolt.fill", tint: Palette.coral)
                Spacer()
                Text("近 7 天 · \(recentInterruptionTotal) 次")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.textSecondary)
            }

            if let top {
                Text("最常見：\(top.reason.displayName)（\(top.count) 次，占 \(Int((Double(top.count) / Double(max(1, recentInterruptionTotal)) * 100).rounded()))%）")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                ForEach(counts) { item in
                    reasonBar(item, maxCount: maxCount)
                }
            }
            .padding(.top, 2)

            Text("看見最常打斷自己的來源，下週只要先調整其中一個。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, corner: 22)
    }

    private func reasonBar(_ item: ReasonCount, maxCount: Int) -> some View {
        let ratio = min(1, max(0.04, Double(item.count) / Double(maxCount)))
        return HStack(spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: item.reason.symbol)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Palette.coral)
                Text(item.reason.displayName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
            }
            .frame(width: 92, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Palette.surfaceMuted)
                    Capsule()
                        .fill(Palette.coral.opacity(0.82))
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(height: 14)

            Text(verbatim: "\(item.count) 次")
                .font(.system(size: 14, weight: .bold).monospacedDigit())
                .foregroundStyle(Palette.textSecondary)
                .frame(width: 42, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(item.reason.displayName)：\(item.count) 次"))
    }

    // MARK: - Actions

    private func generateReport() {
        guard !isGenerating else { return }
        isGenerating = true
        Task { @MainActor in
            let now = Date()
            let stats = StatsBuilder.weeklyStats(sessions: sessions, entries: entries, now: now)
            let result = await ai.weeklyStatement(stats: stats)
            let report = WeeklyReport(
                ownerEmail: ownerEmail,
                weekStart: StatsBuilder.weekStart(now: now),
                generatedAt: Date(),
                text: result.text,
                isOffline: result.isOffline,
                focusMinutes: stats.focusMinutes,
                interruptionCount: stats.interruptionCount,
                avgRecoverySeconds: stats.avgRecoverySeconds
            )
            context.insert(report)
            try? context.save()
            withAnimation(.easeInOut(duration: 0.25)) {
                isGenerating = false
            }
            ReflowTips.hasWeeklyReport = true
            WeeklyReportTip().invalidate(reason: .actionPerformed)
            if UserDefaults.standard.string(forKey: "scrollTo") != nil {
                scrollNonce += 1
            }
        }
    }

    private func handleLaunchArguments() {
        guard !didHandleLaunchArguments else { return }
        didHandleLaunchArguments = true

        if UserDefaults.standard.bool(forKey: "autoQuickAdd") {
            section = .ledger
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(550))
                quickAddRequest = QuickAddRequest(text: String(localized: "剛剛滑了 20 分鐘 IG"), mode: .sentence)
            }
        }

        if UserDefaults.standard.bool(forKey: "autoReport") {
            section = .overview
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(700))
                generateReport()
            }
        } else if UserDefaults.standard.string(forKey: "scrollTo") != nil {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(900))
                scrollNonce += 1
            }
        }
    }
}

// MARK: - Supporting data

private enum FocusRange: String, CaseIterable, Identifiable {
    case week
    case fourWeeks
    case halfYear
    case year

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .week: "7 天"
        case .fourWeeks: "4 週"
        case .halfYear: "6 個月"
        case .year: "1 年"
        }
    }
}

private struct FocusBucket: Identifiable {
    let label: String
    let minutes: Int
    let isCurrent: Bool

    var id: String { label }
}

private struct ReasonCount: Identifiable {
    let reason: InterruptionReason
    let count: Int

    var id: String { reason.rawValue }
}
