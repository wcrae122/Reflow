import ConfettiSwiftUI
import SwiftData
import SwiftUI

/// 中斷後的兩段流程：① 選原因　② 90 秒回神（看回歸卡 → 呼吸 → 挑最小下一步）。
struct InterruptionFlowView: View {
    let session: FocusSession
    let existingInterruption: Interruption?
    let onRecovered: () -> Void
    let onAbandon: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AIService.self) private var ai

    @State private var step: Step
    @State private var interruption: Interruption?
    @State private var selectedReason: InterruptionReason = .notification
    @State private var note = ""
    @State private var chosenStep = ""
    @State private var guidance = ""
    @State private var guidanceIsOffline = true
    @State private var isLoadingGuidance = false
    @State private var confettiTrigger = 0
    @State private var isFinishing = false

    enum Step { case reason, reentry }

    private let reasons = InterruptionReason.allCases

    init(
        session: FocusSession,
        existingInterruption: Interruption? = nil,
        onRecovered: @escaping () -> Void,
        onAbandon: @escaping () -> Void
    ) {
        self.session = session
        self.existingInterruption = existingInterruption
        self.onRecovered = onRecovered
        self.onAbandon = onAbandon
        _step = State(initialValue: existingInterruption == nil ? .reason : .reentry)
        _interruption = State(initialValue: existingInterruption)
    }

    private var stepSuggestions: [String] {
        var items: [String] = []
        let next = session.nextStep.trimmingCharacters(in: .whitespacesAndNewlines)
        if !next.isEmpty { items.append(next) }
        items.append(contentsOf: [
            String(localized: "先做 5 分鐘就好"),
            String(localized: "只打開檔案，不要求進度"),
            String(localized: "先寫下第一行")
        ])
        return items.reduce(into: [String]()) { result, item in
            if !result.contains(item) { result.append(item) }
        }
    }

    var body: some View {
        ZStack {
            Palette.background
                .ignoresSafeArea()

            switch step {
            case .reason:
                reasonStep
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            case .reentry:
                reentryStep
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .confettiCannon(
            trigger: $confettiTrigger,
            num: 48,
            colors: [Palette.accent, Palette.mint, Palette.gold, Palette.violet, Palette.coral],
            confettiSize: 8,
            radius: 320
        )
        .interactiveDismissDisabled()
        .onAppear {
            if chosenStep.isEmpty, let first = stepSuggestions.first {
                chosenStep = first
            }
        }
    }

    // MARK: - Step 1：原因

    private var reasonStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 6) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("先停一下")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(Palette.coral)

                    Text("怎麼了？")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)

                    Text("選一個最接近的原因就好，不用想太久，也不用自責。")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 8)

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(reasons) { reason in
                        reasonButton(reason)
                    }
                }

                TextField("想補充什麼？（選填）", text: $note)
                    .fieldStyle()

                VStack(spacing: 10) {
                    Button {
                        recordInterruption()
                    } label: {
                        Label("開始 90 秒回神", systemImage: "arrow.uturn.backward.circle.fill")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: Palette.mint))

                    Button {
                        dismiss()
                    } label: {
                        Text("先不用，我只是看看")
                    }
                    .buttonStyle(GhostButtonStyle(tint: Palette.textSecondary))
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func reasonButton(_ reason: InterruptionReason) -> some View {
        let selected = selectedReason == reason
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { selectedReason = reason }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(selected ? Palette.coral : Palette.coralSoft)
                        .frame(width: 38, height: 38)
                    Image(systemName: reason.symbol)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(selected ? Palette.onAccent : Palette.coral)
                }
                Text(reason.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(selected ? Palette.coralSoft : Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(selected ? Palette.coral : Palette.stroke, lineWidth: selected ? 1.6 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Step 2：90 秒回神

    private var reentryStep: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            let elapsed = interruption.map { max(0, Int(timeline.date.timeIntervalSince($0.startedAt))) } ?? 0

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 16) {
                        RecoveryRing(elapsed: elapsed)

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Image(systemName: "wind")
                                    .font(.system(size: 12, weight: .bold))
                                Text("90 秒回神")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .foregroundStyle(Palette.mint)

                            Text(elapsed < 90 ? "慢慢來，回到剛才的位置。" : "超過 90 秒也沒關係，你正在回來。")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("不用把落後的補回來，只要完成下面三件小事。")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 8)

                    guidanceCard
                    returnCardStep
                    BreathingCard()
                    nextStepCard

                    VStack(spacing: 8) {
                        Button {
                            completeReentry()
                        } label: {
                            Label("我回來了，繼續專注（+15 點）", systemImage: "arrow.uturn.backward.circle.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: Palette.mint))
                        .disabled(isFinishing)
                        .opacity(isFinishing ? 0.7 : 1)

                        Button {
                            abandon()
                        } label: {
                            Text("今天先到這裡，結束這次專注")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Palette.coral)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)
                        .disabled(isFinishing)
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 22)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
        }
        .task(id: interruption?.id) {
            await loadGuidance()
        }
    }

    private var guidanceCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Palette.accent)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text("回神小語")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.textTertiary)
                    PillLabel(
                        text: guidanceIsOffline ? "離線規則" : "Gemini",
                        tint: guidanceIsOffline ? Palette.textSecondary : Palette.accent
                    )
                }
                if isLoadingGuidance && guidance.isEmpty {
                    Text("正在準備一句回神提醒…")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                } else {
                    Text(guidance.isEmpty ? String(localized: "先吐一口氣，把檔案打開，看最後一行就好。") : guidance)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, corner: 18)
    }

    private var returnCardStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            stepHeader(number: "1", title: "看一眼回歸卡", tint: Palette.accent)

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.gold)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text("我做到哪")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                    Text(session.whereIWas.isEmpty ? String(localized: "還沒開始，先從最小的部分著手。") : session.whereIWas)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider().overlay(Palette.stroke)

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "arrow.turn.down.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.mint)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text("下一步")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                    Text(session.nextStep.isEmpty ? String(localized: "只做 5 分鐘，先打開檔案。") : session.nextStep)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.mint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16, corner: 20)
    }

    private var nextStepCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepHeader(number: "3", title: "只挑一件最小下一步", tint: Palette.mint)

            VStack(spacing: 8) {
                ForEach(stepSuggestions, id: \.self) { item in
                    let selected = chosenStep == item
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) { chosenStep = item }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(selected ? Palette.mint : Palette.textTertiary)
                            Text(item)
                                .font(.system(size: 15, weight: selected ? .bold : .medium))
                                .foregroundStyle(selected ? Palette.textPrimary : Palette.textSecondary)
                                .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(selected ? Palette.mintSoft : Palette.surfaceMuted.opacity(0.6))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(selected ? Palette.mint.opacity(0.5) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16, corner: 20)
    }

    private func stepHeader(number: String, title: LocalizedStringKey, tint: Color) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: number)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
                .background(Circle().fill(tint.opacity(0.14)))
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
        }
    }

    // MARK: - Actions

    private func recordInterruption() {
        let item = Interruption(
            reason: selectedReason,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            startedAt: Date()
        )
        context.insert(item)
        item.session = session
        try? context.save()

        withAnimation(.easeInOut(duration: 0.28)) {
            interruption = item
            step = .reentry
        }
    }

    @MainActor
    private func loadGuidance() async {
        guard let item = interruption, guidance.isEmpty else { return }
        isLoadingGuidance = true
        let result = await ai.reentryGuidance(goal: session.goal, nextStep: session.nextStep, reason: item.reason.displayName)
        guidance = result.text
        guidanceIsOffline = result.isOffline
        isLoadingGuidance = false
    }

    private func completeReentry() {
        guard !isFinishing, let item = interruption else { return }
        isFinishing = true

        let now = Date()
        let seconds = max(1, Int(now.timeIntervalSince(item.startedAt).rounded()))
        item.resumedAt = now
        item.recoverySeconds = seconds
        item.reentryCompleted = true
        let loss = AttentionRules.interruptionLossPoints(recoverySeconds: seconds)
        item.pointsDelta = AttentionRules.recoveryDepositPoints - loss

        insertLedger(
            kind: .withdrawal,
            category: .interruption,
            points: loss,
            minutes: max(1, Int(ceil(Double(seconds) / 60.0))),
            note: item.reason.displayName,
            at: item.startedAt,
            source: .session
        )
        insertLedger(
            kind: .deposit,
            category: .recovery,
            points: AttentionRules.recoveryDepositPoints,
            minutes: 0,
            note: chosenStep.isEmpty ? String(localized: "90 秒回神") : String(localized: "90 秒回神：\(chosenStep)"),
            at: now,
            source: .recovery
        )
        try? context.save()

        confettiTrigger += 1

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(850))
            dismiss()
            onRecovered()
        }
    }

    private func abandon() {
        guard !isFinishing else { return }
        isFinishing = true
        dismiss()
        onAbandon()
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
}

// MARK: - Supporting views

/// 90 秒倒數環。
private struct RecoveryRing: View {
    let elapsed: Int

    private var progress: Double {
        min(1, max(0, Double(elapsed) / 90.0))
    }

    private var remaining: Int {
        max(0, 90 - elapsed)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.stroke, lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0.006, progress))
                .stroke(Palette.mint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))

            VStack(spacing: 0) {
                if elapsed < 90 {
                    Text(verbatim: "\(remaining)")
                        .font(.system(size: 28, weight: .bold).monospacedDigit())
                        .foregroundStyle(Palette.textPrimary)
                    Text("秒")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                } else {
                    Text(verbatim: "\(elapsed)")
                        .font(.system(size: 24, weight: .bold).monospacedDigit())
                        .foregroundStyle(Palette.mint)
                    Text("進行中")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                }
            }
        }
        .frame(width: 88, height: 88)
    }
}

/// 4 秒吸、7 秒停、8 秒吐的呼吸圓。
private struct BreathingCard: View {
    private enum Phase {
        case inhale, hold, exhale

        var title: String {
            switch self {
            case .inhale: String(localized: "吸氣")
            case .hold: String(localized: "停一下")
            case .exhale: String(localized: "吐氣")
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(verbatim: "2")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Palette.violet)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Palette.violetSoft))
                Text("呼吸一下")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                Spacer()
                Text("4 秒吸 · 7 秒停 · 8 秒吐")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
            }

            HStack(spacing: 16) {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                    let time = context.date.timeIntervalSinceReferenceDate
                    let cycle = time.truncatingRemainder(dividingBy: 19)
                    let phase: Phase = cycle < 4 ? .inhale : (cycle < 11 ? .hold : .exhale)
                    let scale: CGFloat = {
                        switch phase {
                        case .inhale: 0.72 + 0.28 * CGFloat(cycle / 4)
                        case .hold: 1.0
                        case .exhale: 1.0 - 0.28 * CGFloat((cycle - 11) / 8)
                        }
                    }()

                    ZStack {
                        Circle()
                            .fill(Palette.violetSoft)
                        Circle()
                            .strokeBorder(Palette.violet.opacity(0.55), lineWidth: 1.5)
                        Text(phase.title)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Palette.violet)
                    }
                    .frame(width: 92, height: 92)
                    .scaleEffect(scale)
                }
                .frame(width: 104, height: 104)

                Text("跟著圓圈慢慢吸、停一下、再吐氣。吐氣比吸氣長，身體會自然慢下來。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16, corner: 20)
    }
}
