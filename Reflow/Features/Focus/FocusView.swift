import SwiftData
import SwiftUI
import TipKit

/// 首頁的三種計時模式，用左右滑動或上方分段切換。
enum TimerMode: String, CaseIterable, Identifiable {
    case focus
    case shortBreak
    case longBreak

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .focus: "專注"
        case .shortBreak: "短休息"
        case .longBreak: "長休息"
        }
    }

    var icon: String {
        switch self {
        case .focus: "timer"
        case .shortBreak: "cup.and.saucer.fill"
        case .longBreak: "leaf.fill"
        }
    }
}

/// 準備開始的休息。
struct BreakSelection: Identifiable {
    let id = UUID()
    let kind: TimerMode
    let minutes: Int
}

/// 「專注」首頁：把時間放在畫面中央，一次只做一件事——開始專注。
/// 上方一行顯示目前綁定的任務與今日累計；下方只有一顆主要按鈕。
struct FocusView: View {
    let ownerEmail: String

    @Environment(AuthService.self) private var auth
    @Query private var sessions: [FocusSession]
    @Query private var tasks: [FocusTask]

    @AppStorage("selectedTaskID") private var selectedTaskID = ""
    @AppStorage("defaultFocusMinutes") private var defaultFocusMinutes = 25
    @AppStorage("shortBreakMinutes") private var shortBreakMinutes = 5
    @AppStorage("longBreakMinutes") private var longBreakMinutes = 15
    @AppStorage("focusCycleCount") private var cycleCount = 4

    @State private var mode: TimerMode = .focus
    @State private var showStartSheet = false
    @State private var presentedSession: FocusSession?
    @State private var presentedBreak: BreakSelection?
    @State private var didHandleLaunchArguments = false

    init(ownerEmail: String) {
        self.ownerEmail = ownerEmail
        _sessions = Query(
            filter: #Predicate<FocusSession> { $0.ownerEmail == ownerEmail },
            sort: [SortDescriptor(\FocusSession.startedAt, order: .reverse)]
        )
        _tasks = Query(
            filter: #Predicate<FocusTask> { $0.ownerEmail == ownerEmail },
            sort: [SortDescriptor(\FocusTask.createdAt, order: .reverse)]
        )
    }

    // MARK: - Derived data

    private var activeSession: FocusSession? {
        sessions.first { $0.status == .active }
    }

    private var finishedSessions: [FocusSession] {
        sessions.filter { $0.status != .active }
    }

    private var todaySessions: [FocusSession] {
        let calendar = Calendar.current
        return finishedSessions.filter { calendar.isDateInToday($0.startedAt) }
    }

    private var todayFocusMinutes: Int {
        todaySessions.reduce(0) { $0 + $1.focusMinutes }
    }

    private var todayCompletedCount: Int {
        todaySessions.filter { $0.status == .completed }.count
    }

    private var streak: Int {
        StatsBuilder.currentStreak(sessions: sessions)
    }

    private var openTasks: [FocusTask] {
        tasks.filter { !$0.isDone }
    }

    private var currentTask: FocusTask? {
        if selectedTaskID == "none" { return nil }
        return openTasks.first { $0.id.uuidString == selectedTaskID } ?? openTasks.first
    }

    private var greetingName: String {
        auth.displayName.isEmpty ? String(localized: "專注旅人") : auth.displayName
    }

    private func minutes(for item: TimerMode) -> Int {
        switch item {
        case .focus: defaultFocusMinutes
        case .shortBreak: shortBreakMinutes
        case .longBreak: longBreakMinutes
        }
    }

    private func setMinutes(_ value: Int, for item: TimerMode) {
        switch item {
        case .focus: defaultFocusMinutes = value
        case .shortBreak: shortBreakMinutes = value
        case .longBreak: longBreakMinutes = value
        }
    }

    private var nextBreakIsLong: Bool {
        todayCompletedCount > 0 && todayCompletedCount % max(1, cycleCount) == 0
    }

    private var primaryTitle: LocalizedStringKey {
        switch mode {
        case .focus: "開始專注"
        case .shortBreak: "開始短休息"
        case .longBreak: "開始長休息"
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background
                    .ignoresSafeArea()

                ScrollView {
                    if let activeSession {
                        activeContent(activeSession)
                    } else {
                        idleContent
                    }
                }
                .scrollIndicators(.hidden)
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showStartSheet) {
                StartFocusSheet(
                    ownerEmail: ownerEmail,
                    initialTask: currentTask,
                    initialMinutes: defaultFocusMinutes
                ) { session in
                    Task { @MainActor in
                        // 等 sheet 收完再開全螢幕專注，避免兩個 presentation 打架。
                        try? await Task.sleep(for: .milliseconds(480))
                        presentedSession = session
                    }
                }
            }
            .fullScreenCover(item: $presentedSession) { session in
                ActiveSessionView(session: session)
            }
            .fullScreenCover(item: $presentedBreak) { item in
                BreakTimerView(kind: item.kind, minutes: item.minutes)
            }
            .task {
                handleLaunchArguments()
            }
            .task(id: finishedSessions.count) {
                ReflowTips.hasCompletedSession = !finishedSessions.isEmpty
            }
        }
    }

    // MARK: - Idle home

    private var idleContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            statusLine
                .padding(.top, 18)
            modeSelector
                .padding(.top, 22)
            timerPager
                .padding(.top, 8)
            hintText
                .padding(.top, 2)
            recentSection
                .padding(.top, 28)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 28)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Date.now.formatted(.dateTime.month(.wide).day().weekday(.wide)))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                Text("嗨，\(greetingName)")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            if streak > 0 {
                HStack(spacing: 5) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("連續 \(streak) 天")
                        .font(.system(size: 14, weight: .bold))
                        .monospacedDigit()
                }
                .foregroundStyle(Palette.gold)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Palette.goldSoft))
                .fixedSize()
            }
        }
    }

    /// 上方只放一行：目前綁定的任務（可換）＋今日已專注時間。
    private var statusLine: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(openTasks) { task in
                    Button {
                        selectedTaskID = task.id.uuidString
                    } label: {
                        if currentTask?.id == task.id {
                            Label(task.title, systemImage: "checkmark")
                        } else {
                            Text(task.title)
                        }
                    }
                }
                if openTasks.isEmpty {
                    Text("到「任務」分頁新增任務")
                }
                if !openTasks.isEmpty {
                    Divider()
                    Button {
                        selectedTaskID = "none"
                    } label: {
                        Label("不指定任務", systemImage: currentTask == nil ? "checkmark" : "minus.circle")
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Palette.accent)
                    Text(currentTask?.title ?? String(localized: "選擇目前任務"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(currentTask == nil ? Palette.accent : Palette.textPrimary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Palette.textTertiary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("目前任務"))

            Spacer(minLength: 8)

            Text("今日 \(todayFocusMinutes) 分鐘")
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .foregroundStyle(Palette.textSecondary)
                .fixedSize()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Palette.stroke, lineWidth: 1)
        )
    }

    private var modeSelector: some View {
        HStack(spacing: 4) {
            ForEach(TimerMode.allCases) { item in
                let selected = mode == item
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { mode = item }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.icon)
                            .font(.system(size: 13, weight: .bold))
                        Text(item.title)
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(selected ? Palette.textPrimary : Palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(selected ? Palette.surface : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(selected ? Palette.stroke : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Palette.surfaceMuted)
        )
    }

    private var timerPager: some View {
        TabView(selection: $mode) {
            timerPage(.focus).tag(TimerMode.focus)
            timerPage(.shortBreak).tag(TimerMode.shortBreak)
            timerPage(.longBreak).tag(TimerMode.longBreak)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: 300)
    }

    private func timerPage(_ item: TimerMode) -> some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            Text(verbatim: String(format: "%02d:00", minutes(for: item)))
                .font(ReflowType.timer)
                .foregroundStyle(item == .focus ? Palette.textPrimary : Palette.mint)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .contentTransition(.numericText())
                .accessibilityLabel(Text(item.title))
            durationMenu(for: item)
            Text(subtitle(for: item))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
    }

    private func subtitle(for item: TimerMode) -> LocalizedStringKey {
        switch item {
        case .focus: "全神貫注，只做一件事"
        case .shortBreak: "離開螢幕，讓注意力沉澱一下"
        case .longBreak: "好好充電，再回來"
        }
    }

    private func durationMenu(for item: TimerMode) -> some View {
        let current = minutes(for: item)
        let options: [Int] = switch item {
        case .focus: [15, 25, 45, 60, 90]
        case .shortBreak: [3, 5, 10]
        case .longBreak: [10, 15, 20, 30]
        }
        return Menu {
            ForEach(options, id: \.self) { value in
                Button {
                    setMinutes(value, for: item)
                } label: {
                    if value == current {
                        Label("\(value) 分鐘", systemImage: "checkmark")
                    } else {
                        Text("\(value) 分鐘")
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("\(current) 分鐘")
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .bold))
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Palette.accent)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Palette.accentSoft))
        }
        .accessibilityLabel(Text("調整時間"))
    }

    private var hintText: some View {
        Group {
            if mode == .focus {
                Text("先寫回歸卡，被打斷時 90 秒帶你回來。")
            } else if nextBreakIsLong {
                Text("今天已完成 \(todayCompletedCount) 次專注，接下來建議「長休息」。")
            } else {
                Text("短休息幫注意力沉澱，長休息適合每 \(cycleCount) 次專注之後。")
            }
        }
        .font(.system(size: 14, weight: .medium))
        .foregroundStyle(Palette.textSecondary)
        .multilineTextAlignment(.center)
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }

    // MARK: - Recent sessions

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                "最近專注",
                subtitle: finishedSessions.isEmpty ? "完成第一段專注後，這裡會列出每一次的表現。" : nil
            )

            if finishedSessions.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("還沒有專注紀錄")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                        Text("從 15 分鐘開始就好，先寫一張回歸卡再按下開始。")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Palette.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .card(padding: 16, corner: 18)
            } else {
                let items = Array(finishedSessions.prefix(5))
                VStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { index in
                        SessionRow(session: items[index])
                        if index < items.count - 1 {
                            Divider()
                                .overlay(Palette.stroke)
                                .padding(.leading, 60)
                        }
                    }
                }
                .card(padding: 4, corner: 20)
            }
        }
    }

    // MARK: - Active session on home

    private func activeContent(_ session: FocusSession) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            HStack(spacing: 8) {
                Circle()
                    .fill(Palette.mint)
                    .frame(width: 8, height: 8)
                Text("專注進行中")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Palette.mint)
                Spacer()
                Text("今日 \(todayFocusMinutes) 分鐘")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.textSecondary)
            }
            .padding(.top, 22)

            Text(session.goal.isEmpty ? String(localized: "未命名的專注") : session.goal)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 18)

            if !session.nextStep.isEmpty {
                Text("下一步：\(session.nextStep)")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }

            TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                let now = timeline.date
                let planned = TimeInterval(session.plannedMinutes * 60)
                let focused = session.focusedSeconds(at: now)
                let remaining = max(0, planned - focused)
                let overtime = max(0, focused - planned)
                VStack(spacing: 10) {
                    Text(verbatim: remaining > 0 ? ActiveSessionView.clock(remaining) : "+" + ActiveSessionView.clock(overtime))
                        .font(ReflowType.timer)
                        .foregroundStyle(remaining > 0 ? Palette.textPrimary : Palette.mint)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .contentTransition(.numericText())
                    Text(remaining > 0 ? "剩餘時間 · 預計 \(session.plannedMinutes) 分鐘" : "時間到了，多專注一點也很好")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 84)
            }

            VStack(spacing: 10) {
                Image(systemName: "rectangle.and.pencil.and.ellipsis")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Palette.gold)
                Text("專注還開著，回來只要一眼。")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                Text("被打斷時，點下方的「回到專注」→「我被打斷了」，用 90 秒把自己帶回來。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .card(padding: 18, corner: 20)
            .padding(.top, 56)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 28)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 8) {
            if let activeSession {
                Button {
                    presentedSession = activeSession
                } label: {
                    Label("回到專注", systemImage: "arrow.clockwise")
                }
                .buttonStyle(PrimaryButtonStyle())
            } else {
                Button {
                    startPrimaryAction()
                } label: {
                    Label(primaryTitle, systemImage: mode == .focus ? "play.fill" : (mode == .shortBreak ? "cup.and.saucer.fill" : "leaf.fill"))
                }
                .buttonStyle(PrimaryButtonStyle(tint: mode == .focus ? Palette.accent : Palette.mint))
                .popoverTip(mode == .focus && finishedSessions.isEmpty ? ReturnCardTip() : nil, arrowEdge: .top)

                Text(mode == .focus ? "開始前會先請你寫一張回歸卡（約 20 秒）。" : "休息不計點，時間到會用通知提醒你。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(Palette.background)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Palette.stroke)
                .frame(height: 1)
        }
    }

    // MARK: - Actions

    private func startPrimaryAction() {
        switch mode {
        case .focus:
            showStartSheet = true
        case .shortBreak:
            presentedBreak = BreakSelection(kind: .shortBreak, minutes: shortBreakMinutes)
        case .longBreak:
            presentedBreak = BreakSelection(kind: .longBreak, minutes: longBreakMinutes)
        }
    }

    private func handleLaunchArguments() {
        guard !didHandleLaunchArguments else { return }
        didHandleLaunchArguments = true

        if UserDefaults.standard.bool(forKey: "autoDraftCard") || UserDefaults.standard.bool(forKey: "autoOpenStart") {
            showStartSheet = true
            return
        }

        if let raw = UserDefaults.standard.string(forKey: "autoBreak") {
            let kind: TimerMode = raw == "long" ? .longBreak : .shortBreak
            mode = kind
            presentedBreak = BreakSelection(kind: kind, minutes: minutes(for: kind))
            return
        }
    }
}

/// 最近專注列表的一列。
struct SessionRow: View {
    let session: FocusSession

    private var completed: Bool { session.status == .completed }

    private var detailText: String {
        let interrupted = session.interruptions.count
        let recovered = session.completedInterruptions.count
        let recoveries = session.interruptions.filter { $0.reentryCompleted }.map(\.recoverySeconds)
        let avg = recoveries.isEmpty ? 0 : recoveries.reduce(0, +) / recoveries.count
        if interrupted == 0 {
            return String(localized: "\(session.focusMinutes) 分鐘 · 沒有中斷")
        }
        if avg > 0 {
            return String(localized: "\(session.focusMinutes) 分鐘 · 中斷 \(interrupted) 次 · 成功回神 \(recovered) 次（平均 \(avg) 秒）")
        }
        return String(localized: "\(session.focusMinutes) 分鐘 · 中斷 \(interrupted) 次 · 成功回神 \(recovered) 次")
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(completed ? Palette.accentSoft : Palette.coralSoft)
                    .frame(width: 36, height: 36)
                Image(systemName: completed ? "checkmark" : "moon.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(completed ? Palette.accent : Palette.coral)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(session.goal.isEmpty ? String(localized: "未命名的專注") : session.goal)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(1)
                Text(detailText)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(2)
                    .lineSpacing(2)
                Text(session.startedAt.formatted(.dateTime.month().day().hour().minute()))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
            }

            Spacer(minLength: 6)

            Text(verbatim: "+\(session.pointsEarned)")
                .font(.system(size: 18, weight: .bold).monospacedDigit())
                .foregroundStyle(Palette.mint)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }
}
