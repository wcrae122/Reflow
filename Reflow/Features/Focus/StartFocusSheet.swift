import SwiftData
import SwiftUI
import TipKit

/// 開始專注的極簡表單：① 想做什麼、綁定哪個任務 ② 回歸卡 ③ 專注多久。
/// 一次只回答一個問題；主要動作固定在底部。
struct StartFocusSheet: View {
    let ownerEmail: String
    let onStarted: (FocusSession) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AIService.self) private var ai
    @Query private var tasks: [FocusTask]

    @State private var goal = ""
    @State private var rawNote = ""
    @State private var whereIWas = ""
    @State private var nextStep = ""
    @State private var plannedMinutes: Int
    @State private var selectedTaskID: UUID?
    @State private var isDraftingCard = false
    @State private var cardNotice: String?
    @State private var cardError: String?
    @State private var cardFromAI = false
    @State private var showAssistant: Bool
    @State private var didAutoDraft = false

    init(
        ownerEmail: String,
        initialTask: FocusTask? = nil,
        initialMinutes: Int = 25,
        onStarted: @escaping (FocusSession) -> Void
    ) {
        self.ownerEmail = ownerEmail
        self.onStarted = onStarted
        let email = ownerEmail
        _tasks = Query(
            filter: #Predicate<FocusTask> { $0.ownerEmail == email },
            sort: [SortDescriptor(\FocusTask.createdAt, order: .reverse)]
        )
        _plannedMinutes = State(initialValue: initialMinutes)
        _selectedTaskID = State(initialValue: initialTask?.id)
        _showAssistant = State(initialValue: UserDefaults.standard.bool(forKey: "autoDraftCard"))
    }

    private var openTasks: [FocusTask] {
        tasks.filter { !$0.isDone }
    }

    private var durations: [Int] {
        var values = [15, 25, 45, 60, 90]
        if !values.contains(plannedMinutes) {
            values.append(plannedMinutes)
            values.sort()
        }
        return values
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("三個小步驟，寫完就開始。")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Palette.textSecondary)
                                .padding(.horizontal, 4)

                            goalStep
                            returnCardStep
                                .id("returnCard")
                            durationStep
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 6)
                        .padding(.bottom, 28)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: cardNotice) { _, newValue in
                        guard newValue != nil else { return }
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo("returnCard", anchor: .center)
                        }
                    }
                    .onAppear {
                        handleAutoDraft()
                    }
                }
            }
            .navigationTitle("開始一段專注")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Palette.background)
    }

    // MARK: - Step 1

    private var goalStep: some View {
        stepCard(number: "1", title: "這次想完成什麼？", subtitle: "一句話就好，會顯示在專注畫面上。") {
            TextField("例：寫完期末專案的方法章節", text: $goal)
                .fieldStyle()

            if !openTasks.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("綁定今日任務（選填）")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            taskChip(task: nil)
                            ForEach(openTasks) { task in
                                taskChip(task: task)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }

    private func taskChip(task: FocusTask?) -> some View {
        let selected = selectedTaskID == task?.id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTaskID = task?.id
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14, weight: .bold))
                Text(task?.title ?? String(localized: "不指定"))
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(selected ? Palette.accentSoft : Palette.surfaceMuted)
            )
            .overlay(
                Capsule()
                    .strokeBorder(selected ? Palette.accent.opacity(0.45) : Palette.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Step 2

    private var returnCardStep: some View {
        stepCard(
            number: "2",
            title: "回歸卡",
            subtitle: "被打斷時，這兩句話會帶你回來。"
        ) {
            cardField(
                icon: "checkmark.circle.fill",
                tint: Palette.gold,
                label: "我做到哪",
                placeholder: "例：架構圖畫好了",
                text: $whereIWas
            )
            cardField(
                icon: "arrow.turn.down.right",
                tint: Palette.mint,
                label: "下一步",
                placeholder: "例：先寫方法章節那段",
                text: $nextStep
            )

            if showAssistant {
                assistantArea
            } else {
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) { showAssistant = true }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("我有草稿，幫我整理成兩句")
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Palette.accentSoft)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var assistantArea: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("想得有點亂？把剛才做的貼在這裡，讓 Gemini 幫你濃縮成兩句。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            ZStack(alignment: .topLeading) {
                if rawNote.isEmpty {
                    Text("把腦中亂亂的進度打在這裡，我們幫你濃縮成「我做到哪、下一步是什麼」。")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(Palette.textTertiary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $rawNote)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Palette.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .frame(minHeight: 104, maxHeight: 150)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )

            Button {
                draftCard()
            } label: {
                HStack(spacing: 8) {
                    if isDraftingCard {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Palette.onAccent)
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(ai.hasAPIKey ? "Gemini 幫我整理" : "幫我整理成兩句")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isDraftingCard)

            if let cardNotice {
                Label(cardNotice, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.mint)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Palette.accentSoft)
        )
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private func cardField(
        icon: String,
        tint: Color,
        label: LocalizedStringKey,
        placeholder: LocalizedStringKey,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(tint)
                Text(label)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
            }
            TextField(placeholder, text: text)
                .fieldStyle()
        }
    }

    // MARK: - Step 3

    private var durationStep: some View {
        stepCard(number: "3", title: "要專注多久？", subtitle: "時間到會用本機通知提醒你。") {
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(durations, id: \.self) { minutes in
                    durationChip(minutes)
                }
            }
        }
    }

    private func durationChip(_ minutes: Int) -> some View {
        let selected = plannedMinutes == minutes
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { plannedMinutes = minutes }
        } label: {
            VStack(spacing: 1) {
                Text(verbatim: "\(minutes)")
                    .font(.system(size: 22, weight: .bold).monospacedDigit())
                Text("分鐘")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(selected ? Palette.onAccent : Palette.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? Palette.accent : Palette.surfaceMuted)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Shared card

    private func stepCard<Content: View>(
        number: String,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 11) {
                Text(verbatim: number)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Palette.accentSoft))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Palette.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }

            content()
        }
        .card(padding: 18, corner: 22)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 10) {
            if let cardError {
                Label(cardError, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.coral)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }

            Button {
                startSession()
            } label: {
                Label("開始專注", systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(Palette.background.ignoresSafeArea())
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.stroke).frame(height: 1)
        }
    }

    // MARK: - Actions

    private func draftCard() {
        guard !isDraftingCard else { return }
        cardError = nil
        isDraftingCard = true
        let currentGoal = goal
        let currentNote = rawNote
        Task {
            let suggestion = await ai.makeReturnCard(goal: currentGoal, rawText: currentNote)
            withAnimation(.easeInOut(duration: 0.25)) {
                whereIWas = suggestion.whereIWas
                nextStep = suggestion.nextStep
                cardFromAI = !suggestion.isOffline
                cardNotice = suggestion.isOffline
                    ? String(localized: "已用離線規則整理成回歸卡，可以再手動微調。")
                    : String(localized: "Gemini 已幫你整理成回歸卡，可以再手動微調。")
                isDraftingCard = false
            }
        }
    }

    private func startSession() {
        cardError = nil
        let trimmedWhere = whereIWas.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNext = nextStep.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !(trimmedWhere.isEmpty && trimmedNext.isEmpty) else {
            withAnimation {
                cardError = String(localized: "先寫下回歸卡：我做到哪、下一步是什麼。")
            }
            return
        }

        ReturnCardTip().invalidate(reason: .actionPerformed)
        let trimmedGoal = goal.trimmingCharacters(in: .whitespacesAndNewlines)
        let session = FocusSession(
            ownerEmail: ownerEmail,
            goal: trimmedGoal.isEmpty ? String(localized: "未命名的專注") : trimmedGoal,
            whereIWas: trimmedWhere,
            nextStep: trimmedNext,
            plannedMinutes: plannedMinutes,
            startedAt: Date(),
            cardFromAI: cardFromAI,
            taskID: selectedTaskID
        )
        context.insert(session)
        try? context.save()

        if !ProcessInfo.processInfo.arguments.contains("-noNotify") {
            FocusNotifications.scheduleEnd(for: session)
        }

        dismiss()
        onStarted(session)
    }

    private func handleAutoDraft() {
        guard !didAutoDraft else { return }
        didAutoDraft = true
        guard UserDefaults.standard.bool(forKey: "autoDraftCard") else { return }
        goal = String(localized: "寫完期末專案的方法章節")
        rawNote = String(localized: "架構圖跟資料流程圖都畫好了，方法章節還沒開始寫，等一下要先把三筆範例紀錄補進去，再跑一次流程檢查")
        showAssistant = true
        if selectedTaskID == nil, let first = openTasks.first {
            selectedTaskID = first.id
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            draftCard()
        }
    }
}
