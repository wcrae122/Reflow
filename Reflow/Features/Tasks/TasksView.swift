import SwiftData
import SwiftUI

/// 「任務」：今天的待辦清單。每件任務都能綁定專注，完成的專注分鐘會累積回來。
struct TasksView: View {
    let ownerEmail: String

    @Environment(\.modelContext) private var context
    @Query private var tasks: [FocusTask]

    @AppStorage("selectedTaskID") private var selectedTaskID = ""
    @AppStorage("defaultFocusMinutes") private var defaultFocusMinutes = 25

    @State private var newTitle = ""
    @State private var startRequest: TaskStartRequest?
    @State private var presentedSession: FocusSession?
    @FocusState private var inputFocused: Bool

    init(ownerEmail: String) {
        self.ownerEmail = ownerEmail
        let email = ownerEmail
        _tasks = Query(
            filter: #Predicate<FocusTask> { $0.ownerEmail == email },
            sort: [SortDescriptor(\FocusTask.createdAt, order: .reverse)]
        )
    }

    private var openTasks: [FocusTask] {
        tasks.filter { !$0.isDone }
    }

    private var completedTasks: [FocusTask] {
        tasks.filter(\.isDone).sorted { ($0.doneAt ?? $0.createdAt) > ($1.doneAt ?? $1.createdAt) }
    }

    private var currentTaskID: String {
        if selectedTaskID == "none" { return "none" }
        if let chosen = openTasks.first(where: { $0.id.uuidString == selectedTaskID }) {
            return chosen.id.uuidString
        }
        return openTasks.first?.id.uuidString ?? ""
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        PageHeader("任務", subtitle: "把今天要做的事寫下來，開始專注時就能綁定，累積專注分鐘。")

                        addBar

                        openSection
                        completedSection

                        if !tasks.isEmpty {
                            Text("長按任務可以刪除；點圓圈完成，點 ▶ 直接開始專注。")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Palette.textTertiary)
                                .multilineTextAlignment(.center)
                                .lineSpacing(3)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 2)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 36)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $startRequest) { request in
                StartFocusSheet(
                    ownerEmail: ownerEmail,
                    initialTask: request.task,
                    initialMinutes: defaultFocusMinutes
                ) { session in
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(480))
                        presentedSession = session
                    }
                }
            }
            .fullScreenCover(item: $presentedSession) { session in
                ActiveSessionView(session: session)
            }
        }
    }

    // MARK: - Add

    private var addBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("新增今日任務，例如：讀完統計第四章", text: $newTitle)
                    .fieldStyle()
                    .focused($inputFocused)
                    .submitLabel(.done)
                    .onSubmit { addTask() }

                Button {
                    addTask()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                        .frame(width: 52, height: 52)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(canAdd ? Palette.accent : Palette.textTertiary)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canAdd)
                .accessibilityLabel(Text("新增任務"))
            }

            Text("一次只列今天真的做得到的 1–3 件事。")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
                .padding(.horizontal, 2)
        }
    }

    private var canAdd: Bool {
        !newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Open tasks

    private var openSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                "待辦",
                subtitle: openTasks.isEmpty ? nil : "\(openTasks.count) 件 · 點一下設為首頁目前任務"
            )

            if openTasks.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "checklist")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("今天還沒有待辦")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                        Text("在上面輸入一件小事，完成後打勾；開始專注時就能選它。")
                            .font(.system(size: 15, weight: .regular))
                            .foregroundStyle(Palette.textSecondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(padding: 16, corner: 18)
            } else {
                VStack(spacing: 4) {
                    ForEach(openTasks) { task in
                        openRow(task)
                    }
                }
                .card(padding: 6, corner: 20)
            }
        }
    }

    private func openRow(_ task: FocusTask) -> some View {
        let isCurrent = task.id.uuidString == currentTaskID
        return HStack(spacing: 10) {
            Button {
                toggleDone(task, done: true)
            } label: {
                Image(systemName: "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
                    .frame(width: 34, height: 38)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("完成任務"))

            Button {
                selectedTaskID = task.id.uuidString
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        if task.focusedMinutes > 0 {
                            Label("已累積 \(task.focusedMinutes) 分鐘", systemImage: "timer")
                                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Palette.accent)
                        } else {
                            Text("尚未累積專注")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Palette.textTertiary)
                        }
                        if isCurrent {
                            PillLabel(text: "目前任務", tint: Palette.accent)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(isCurrent ? "目前任務：\(task.title)" : "設為目前任務：\(task.title)"))

            Button {
                startRequest = TaskStartRequest(task: task)
            } label: {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: 29, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("開始專注：\(task.title)"))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isCurrent ? Palette.accentSoft.opacity(0.75) : Color.clear)
        )
        .contextMenu {
            Button {
                selectedTaskID = task.id.uuidString
            } label: {
                Label("設為目前任務", systemImage: "checklist")
            }
            Button(role: .destructive) {
                delete(task)
            } label: {
                Label("刪除", systemImage: "trash")
            }
        }
    }

    // MARK: - Completed tasks

    @ViewBuilder
    private var completedSection: some View {
        if !completedTasks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader("已完成", subtitle: "\(completedTasks.count) 件 · 點圓圈可以復原")

                VStack(spacing: 4) {
                    ForEach(completedTasks) { task in
                        completedRow(task)
                    }
                }
                .card(padding: 6, corner: 20)
            }
        }
    }

    private func completedRow(_ task: FocusTask) -> some View {
        HStack(spacing: 10) {
            Button {
                toggleDone(task, done: false)
            } label: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Palette.mint)
                    .frame(width: 34, height: 38)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("復原任務"))

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .strikethrough(true, color: Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(task.focusedMinutes > 0 ? String(localized: "總共專注 \(task.focusedMinutes) 分鐘") : String(localized: "沒有專注紀錄"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                startRequest = TaskStartRequest(task: task)
            } label: {
                Image(systemName: "play.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("再次專注：\(task.title)"))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .contextMenu {
            Button(role: .destructive) {
                delete(task)
            } label: {
                Label("刪除", systemImage: "trash")
            }
        }
    }

    // MARK: - Actions

    private func addTask() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let wasEmpty = openTasks.isEmpty
        let task = FocusTask(ownerEmail: ownerEmail, title: title, createdAt: Date())
        context.insert(task)
        try? context.save()
        if wasEmpty || selectedTaskID == "none" {
            selectedTaskID = task.id.uuidString
        }
        newTitle = ""
        inputFocused = true
    }

    private func toggleDone(_ task: FocusTask, done: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) {
            task.isDone = done
            task.doneAt = done ? Date() : nil
            if done, task.id.uuidString == currentTaskID {
                selectedTaskID = ""
            }
        }
        try? context.save()
    }

    private func delete(_ task: FocusTask) {
        withAnimation(.easeInOut(duration: 0.2)) {
            if task.id.uuidString == currentTaskID || task.id.uuidString == selectedTaskID {
                selectedTaskID = ""
            }
            context.delete(task)
        }
        try? context.save()
    }
}

private struct TaskStartRequest: Identifiable {
    let id = UUID()
    let task: FocusTask?
}
