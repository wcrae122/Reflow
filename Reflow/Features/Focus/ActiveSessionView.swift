import ConfettiSwiftUI
import SwiftData
import SwiftUI

/// 專注進行中：把介面收乾淨，只留下倒數、綁定的任務與「我被打斷了」。
/// 背景用專注畫布色，和休息的淡綠色分開；淺色與深色模式都跟隨設定。
struct ActiveSessionView: View {
    let session: FocusSession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Query private var tasks: [FocusTask]

    @State private var showInterruption = false
    @State private var preexistingInterruption: Interruption?
    @State private var pendingAbandon = false
    @State private var showEndConfirmation = false
    @State private var showAbandonConfirmation = false
    @State private var showBackgroundPrompt = false
    @State private var backgroundedAt: Date?
    @State private var didHandleAutoInterrupt = false
    @State private var confettiTrigger = 0
    @State private var showCompletion = false
    @State private var summaryMinutes = 0
    @State private var summaryEarned = 0
    @State private var summaryInterruptions = 0

    init(session: FocusSession) {
        self.session = session
        let email = session.ownerEmail
        _tasks = Query(
            filter: #Predicate<FocusTask> { $0.ownerEmail == email },
            sort: [SortDescriptor(\FocusTask.createdAt, order: .reverse)]
        )
    }

    private var boundTask: FocusTask? {
        guard let taskID = session.taskID else { return nil }
        return tasks.first { $0.id == taskID }
    }

    var body: some View {
        ZStack {
            Palette.focusCanvas.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    topBar
                    titleBlock
                    timerRing
                    returnCard
                    actionArea
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 36)
            }
            .scrollIndicators(.hidden)

            if showCompletion {
                completionOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .confettiCannon(
            trigger: $confettiTrigger,
            num: 56,
            colors: [Palette.accent, Palette.mint, Palette.gold, Palette.violet, Palette.coral],
            confettiSize: 8,
            radius: 340
        )
        .sheet(isPresented: $showInterruption) {
            InterruptionFlowView(
                session: session,
                existingInterruption: preexistingInterruption,
                onRecovered: {
                    preexistingInterruption = nil
                },
                onAbandon: {
                    preexistingInterruption = nil
                    pendingAbandon = true
                }
            )
        }
        .onChange(of: showInterruption) { _, isShowing in
            guard !isShowing else { return }
            preexistingInterruption = nil
            if pendingAbandon {
                pendingAbandon = false
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(380))
                    finish(abandoned: true)
                }
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhase(newPhase)
        }
        .onAppear {
            if !ProcessInfo.processInfo.arguments.contains("-noNotify") {
                FocusNotifications.scheduleEnd(for: session)
            }
        }
        .task {
            handleAutoInterrupt()
        }
        .confirmationDialog(
            "時間還沒到，要提前完成嗎？",
            isPresented: $showEndConfirmation,
            titleVisibility: .visible
        ) {
            Button("完成並存入專注點數") { finish(abandoned: false) }
            Button("繼續專注", role: .cancel) {}
        } message: {
            Text("已完成的部分會依分鐘數存入帳本，也會累積到綁定的任務。")
        }
        .confirmationDialog(
            "要放棄這次專注嗎？",
            isPresented: $showAbandonConfirmation,
            titleVisibility: .visible
        ) {
            Button("放棄這次專注", role: .destructive) { finish(abandoned: true) }
            Button("繼續專注", role: .cancel) {}
        } message: {
            Text("放棄不會獲得專注點數，已發生的中斷仍會記為支出。")
        }
        .alert("剛剛離開了 Reflow", isPresented: $showBackgroundPrompt) {
            Button("記一筆中斷") {
                preexistingInterruption = nil
                showInterruption = true
            }
            Button("沒有，繼續專注", role: .cancel) {}
        } message: {
            Text("你離開了幾秒鐘。要把這段時間記成一次中斷，用 90 秒回神帶自己回來嗎？")
        }
    }

    // MARK: - Top

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(Palette.accent)
                    .frame(width: 7, height: 7)
                Text("專注中")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.accent)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Palette.accentSoft))

            Spacer()

            Button {
                dismiss()
            } label: {
                Label("收起", systemImage: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Palette.surfaceMuted))
            }
            .buttonStyle(.plain)
        }
    }

    private var titleBlock: some View {
        VStack(spacing: 6) {
            if let boundTask {
                Text("任務 · \(boundTask.title)")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .lineLimit(1)
            }
            Text(session.goal.isEmpty ? String(localized: "未命名的專注") : session.goal)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("預計 \(session.plannedMinutes) 分鐘 · 開始於 \(session.startedAt.formatted(.dateTime.hour().minute()))")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    // MARK: - Timer

    private var timerRing: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            let now = timeline.date
            let focused = session.focusedSeconds(at: now)
            let planned = TimeInterval(session.plannedMinutes * 60)
            let progress = min(1, max(0, focused / planned))
            let remaining = max(0, planned - focused)
            let overtime = max(0, focused - planned)
            let reached = progress >= 1

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Palette.stroke, lineWidth: 12)

                    Circle()
                        .trim(from: 0, to: max(0.006, progress))
                        .stroke(
                            reached ? Palette.mint : Palette.accent,
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.4), value: progress)

                    VStack(spacing: 4) {
                        Text(reached ? String(localized: "已達成") : String(localized: "剩餘時間"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(reached ? Palette.mint : Palette.textTertiary)
                        Text(verbatim: reached ? "+" + Self.clock(overtime) : Self.clock(remaining))
                            .font(.system(size: 54, weight: .bold).monospacedDigit())
                            .foregroundStyle(reached ? Palette.mint : Palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .contentTransition(.numericText())
                        Text(reached ? String(localized: "多專注一點也很好") : String(localized: "一次只做這一件事"))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Palette.textSecondary)
                    }
                    .padding(.horizontal, 34)
                }
                .frame(width: 258, height: 258)
                .padding(.top, 2)

                HStack(spacing: 0) {
                    timerMetric(title: "已專注", value: Self.clock(focused), tint: Palette.accent)
                    timerMetric(title: "中斷", value: "\(session.interruptions.count) 次", tint: Palette.coral)
                    timerMetric(title: "已回神", value: "\(session.completedInterruptions.count) 次", tint: Palette.mint)
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func timerMetric(title: LocalizedStringKey, value: String, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
            Text(verbatim: value)
                .font(.system(size: 17, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Return card

    private var returnCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardTitle("回歸卡", systemImage: "rectangle.and.pencil.and.ellipsis")
                Spacer()
                if session.cardFromAI {
                    PillLabel(text: "Gemini 整理", tint: Palette.accent)
                }
            }

            cardLine(
                label: "我做到哪",
                text: session.whereIWas.isEmpty ? String(localized: "（沒有填寫）") : session.whereIWas,
                icon: "checkmark.circle.fill",
                tint: Palette.gold
            )
            cardLine(
                label: "下一步",
                text: session.nextStep.isEmpty ? String(localized: "（沒有填寫）") : session.nextStep,
                icon: "arrow.turn.down.right",
                tint: Palette.mint
            )
        }
        .card(padding: 16, corner: 22)
    }

    private func cardLine(label: LocalizedStringKey, text: String, icon: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                Text(text)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private var actionArea: some View {
        VStack(spacing: 10) {
            Button {
                preexistingInterruption = nil
                showInterruption = true
            } label: {
                Label("我被打斷了", systemImage: "bolt.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tint: Palette.coral))

            Text("不用自責，先選原因，再用 90 秒把自己帶回來。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                requestFinish()
            } label: {
                Label("完成這次專注", systemImage: "checkmark.circle")
            }
            .buttonStyle(SecondaryButtonStyle())
            .padding(.top, 4)

            Button {
                showAbandonConfirmation = true
            } label: {
                Text("放棄這次專注")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Completion

    private var completionOverlay: some View {
        ZStack {
            Palette.background.opacity(0.98)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(summaryMinutes >= 1 ? Palette.accentSoft : Palette.surfaceMuted)
                        .frame(width: 78, height: 78)
                    Image(systemName: summaryMinutes >= 1 ? "checkmark" : "moon.zzz.fill")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(summaryMinutes >= 1 ? Palette.accent : Palette.textSecondary)
                }

                Text(summaryMinutes >= 1 ? "專注完成！" : "先休息一下")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)

                if summaryMinutes >= 1 {
                    Text("這次專注 \(summaryMinutes) 分鐘，中斷 \(summaryInterruptions) 次。")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.center)
                    Text("+\(summaryEarned) 點已存入注意力帳本")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.mint)
                    if boundTask != nil {
                        Text("也累積到「\(boundTask?.title ?? "")」")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Palette.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                } else {
                    Text("時間還不到 1 分鐘，這次不計點。準備好再重新開始。")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    dismiss()
                } label: {
                    Text("回到專注頁")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 6)
            }
            .card(padding: 24, corner: 26)
            .padding(.horizontal, 26)
        }
    }

    // MARK: - Logic

    /// 把剩餘秒數格式化成 mm:ss，超過 99 分鐘仍可顯示。
    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private func requestFinish() {
        let focused = session.focusedSeconds(at: Date())
        if focused >= TimeInterval(session.plannedMinutes * 60) {
            finish(abandoned: false)
        } else {
            showEndConfirmation = true
        }
    }

    private func finish(abandoned: Bool) {
        guard session.status == .active else { return }
        let now = Date()

        // 若有尚未結束的中斷，先把它關閉並記成支出。
        for item in session.interruptions where item.resumedAt == nil {
            item.resumedAt = now
            item.reentryCompleted = false
            let seconds = max(0, Int(now.timeIntervalSince(item.startedAt).rounded()))
            item.recoverySeconds = seconds
            let loss = AttentionRules.interruptionLossPoints(recoverySeconds: seconds)
            item.pointsDelta = -loss
            insertLedger(
                kind: .withdrawal,
                category: .interruption,
                points: loss,
                minutes: max(1, Int(ceil(Double(seconds) / 60.0))),
                note: item.reason.displayName,
                at: item.startedAt,
                source: .session
            )
        }

        session.endedAt = now
        let focused = session.focusedSeconds(at: now)
        let minutes = max(0, Int((focused / 60.0).rounded()))
        let recoveredCount = session.completedInterruptions.count
        let earned = recoveredCount * AttentionRules.recoveryDepositPoints + (abandoned || minutes < 1 ? 0 : minutes)

        session.focusMinutes = minutes
        session.pointsEarned = earned
        session.status = (abandoned || minutes < 1) ? .endedEarly : .completed

        if !abandoned, minutes >= 1 {
            insertLedger(
                kind: .deposit,
                category: .deepFocus,
                points: minutes,
                minutes: minutes,
                note: session.goal,
                at: now,
                source: .session
            )
            // 把這次專注的分鐘數累積到綁定的任務。
            if let taskID = session.taskID, let task = tasks.first(where: { $0.id == taskID }) {
                task.focusedMinutes += minutes
            }
        }

        try? context.save()
        FocusNotifications.cancelEnd()

        if abandoned {
            dismiss()
            return
        }

        summaryMinutes = minutes
        summaryEarned = earned
        summaryInterruptions = session.interruptions.count
        withAnimation(.spring(duration: 0.4)) {
            showCompletion = true
        }
        if minutes >= 1 {
            confettiTrigger += 1
        }
    }

    private func insertLedger(
        kind: LedgerKind,
        category: LedgerCategory,
        points: Int,
        minutes: Int,
        note: String,
        at date: Date,
        source: EntrySource
    ) {
        let entry = LedgerEntry(
            ownerEmail: session.ownerEmail,
            kind: kind,
            category: category,
            points: points,
            minutes: minutes,
            note: note,
            timestamp: date,
            source: source,
            sessionID: session.id
        )
        context.insert(entry)
    }

    private func handleScenePhase(_ newPhase: ScenePhase) {
        if newPhase == .background {
            guard session.status == .active, !showInterruption, !showCompletion else { return }
            guard !session.interruptions.contains(where: { $0.resumedAt == nil }) else { return }
            backgroundedAt = Date()
        } else if newPhase == .active {
            guard let since = backgroundedAt, session.status == .active else { return }
            backgroundedAt = nil
            if Date().timeIntervalSince(since) > 5, !showInterruption, !showCompletion {
                showBackgroundPrompt = true
            }
        }
    }

    private func handleAutoInterrupt() {
        guard !didHandleAutoInterrupt else { return }
        didHandleAutoInterrupt = true

        guard let raw = UserDefaults.standard.string(forKey: "autoInterrupt") else { return }

        // 截圖用：-autoInterrupt picker 直接打開「選原因」那一步。
        if raw == "picker" {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                showInterruption = true
            }
            return
        }

        guard let reason = InterruptionReason(rawValue: raw) else { return }

        let item = Interruption(reason: reason, note: "", startedAt: Date())
        context.insert(item)
        item.session = session
        try? context.save()
        preexistingInterruption = item

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            showInterruption = true
        }
    }
}
