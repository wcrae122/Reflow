import SwiftData
import SwiftUI
import UIKit

struct SettingsView: View {
    let ownerEmail: String

    @Environment(\.modelContext) private var context
    @Environment(AuthService.self) private var auth
    @Environment(AIService.self) private var ai
    @Query private var entries: [LedgerEntry]
    @Query private var sessions: [FocusSession]
    @Query private var reports: [WeeklyReport]

    @AppStorage("defaultFocusMinutes") private var defaultFocusMinutes = 25
    @AppStorage("shortBreakMinutes") private var shortBreakMinutes = 5
    @AppStorage("longBreakMinutes") private var longBreakMinutes = 15
    @AppStorage("focusCycleCount") private var cycleCount = 4
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("selectedTaskID") private var selectedTaskID = ""

    @State private var showClearConfirmation = false
    @State private var showSignOutConfirmation = false
    @State private var showHelp = false
    @State private var message: String?
    @State private var scrollNonce = 0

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
    }

    private var totalFocusMinutes: Int {
        sessions.filter { $0.status != .active }.reduce(0) { $0 + $1.focusMinutes }
    }

    private var initials: String {
        let name = auth.displayName.isEmpty ? ownerEmail : auth.displayName
        return String(name.prefix(1)).uppercased()
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            PageHeader("設定")
                                .id("top")

                            profileCard
                            rhythmSection
                                .id("rhythm")
                            appearanceSection
                                .id("appearance")
                            dataSection
                                .id("data")
                            aboutSection
                                .id("about")
                            signOutButton
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 36)
                    }
                    .scrollIndicators(.hidden)
                    .task(id: scrollNonce) {
                        guard scrollNonce > 0,
                              let anchor = UserDefaults.standard.string(forKey: "scrollTo"),
                              ["rhythm", "appearance", "about"].contains(anchor) else { return }
                        try? await Task.sleep(for: .milliseconds(450))
                        withAnimation(.easeInOut(duration: 0.3)) {
                            proxy.scrollTo(anchor, anchor: .top)
                        }
                    }
                    .task {
                        guard let anchor = UserDefaults.standard.string(forKey: "scrollTo") else { return }
                        if ["ai", "data", "help"].contains(anchor) {
                            try? await Task.sleep(for: .milliseconds(700))
                            showHelp = true
                            return
                        }
                        try? await Task.sleep(for: .milliseconds(900))
                        scrollNonce += 1
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showHelp) {
                HelpSheet(aiEnabled: ai.hasAPIKey)
            }
            .alert("Reflow", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("好") { message = nil }
            } message: {
                Text(message ?? "")
            }
            .confirmationDialog(
                "清除所有注意力紀錄？",
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("清除紀錄", role: .destructive) { clearData() }
            } message: {
                Text("任務、專注、中斷、帳本與帳單都會刪除，這個動作無法復原。帳號會保留。")
            }
            .confirmationDialog(
                "要登出嗎？",
                isPresented: $showSignOutConfirmation,
                titleVisibility: .visible
            ) {
                Button("登出", role: .destructive) { auth.signOut() }
            } message: {
                Text("紀錄會留在裝置上，下次登入同一帳號就看得到。")
            }
        }
    }

    // MARK: - Profile

    private var profileCard: some View {
        HStack(spacing: 14) {
            Text(initials)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 60, height: 60)
                .background(Circle().fill(Palette.accent))

            VStack(alignment: .leading, spacing: 4) {
                Text(auth.displayName.isEmpty ? "專注旅人" : auth.displayName)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)
                Text(verbatim: ownerEmail)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineLimit(1)
                Text("已記 \(entries.count) 筆注意力 · 累積專注 \(totalFocusMinutes) 分鐘")
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Palette.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 18, corner: 22)
    }

    // MARK: - Rhythm

    private var rhythmSection: some View {
        settingsCard(title: "專注節奏", icon: "timer") {
            stepperRow(
                title: "專注時間",
                value: $defaultFocusMinutes,
                range: 5...120,
                step: 5,
                unit: "分鐘"
            )

            Divider().overlay(Palette.stroke)

            stepperRow(
                title: "短休息",
                value: $shortBreakMinutes,
                range: 1...30,
                step: 1,
                unit: "分鐘"
            )

            Divider().overlay(Palette.stroke)

            stepperRow(
                title: "長休息",
                value: $longBreakMinutes,
                range: 5...60,
                step: 5,
                unit: "分鐘"
            )

            Divider().overlay(Palette.stroke)

            stepperRow(
                title: "循環次數",
                subtitle: "每幾次專注後建議長休息。",
                value: $cycleCount,
                range: 2...8,
                step: 1,
                unit: "次"
            )
        }
    }

    private func stepperRow(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        value: Binding<Int>,
        range: ClosedRange<Int>,
        step: Int,
        unit: LocalizedStringKey
    ) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)

            HStack(spacing: 6) {
                stepButton(icon: "minus", enabled: value.wrappedValue > range.lowerBound) {
                    value.wrappedValue = max(range.lowerBound, value.wrappedValue - step)
                }
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(verbatim: "\(value.wrappedValue)")
                        .font(.system(size: 19, weight: .bold).monospacedDigit())
                        .foregroundStyle(Palette.textPrimary)
                        .contentTransition(.numericText())
                    Text(unit)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                }
                .frame(minWidth: 54)
                stepButton(icon: "plus", enabled: value.wrappedValue < range.upperBound) {
                    value.wrappedValue = min(range.upperBound, value.wrappedValue + step)
                }
            }
        }
    }

    private func stepButton(icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(enabled ? Palette.accent : Palette.textTertiary.opacity(0.5))
                .frame(width: 34, height: 34)
                .background(Circle().fill(enabled ? Palette.accentSoft : Palette.surfaceMuted))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(icon == "plus" ? "增加" : "減少"))
    }

    // MARK: - Appearance & notifications

    private var appearanceSection: some View {
        settingsCard(title: "外觀與通知", icon: "paintbrush") {
            VStack(alignment: .leading, spacing: 9) {
                Text("外觀")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)

                HStack(spacing: 8) {
                    appearanceChip(value: "system", title: "跟隨系統", icon: "circle.lefthalf.filled")
                    appearanceChip(value: "light", title: "淺色", icon: "sun.max.fill")
                    appearanceChip(value: "dark", title: "深色", icon: "moon.fill")
                }
                .padding(.top, 2)
            }

            Divider().overlay(Palette.stroke)

            settingActionRow(
                title: "本機通知",
                icon: "bell.badge.fill",
                buttonTitle: "通知設定"
            ) {
                openSystemSettings()
            }

            Divider().overlay(Palette.stroke)

            settingActionRow(
                title: "語言",
                icon: "globe",
                buttonTitle: "系統設定"
            ) {
                openSystemSettings()
            }
        }
    }

    private func appearanceChip(value: String, title: LocalizedStringKey, icon: String) -> some View {
        let selected = appearance == value
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { appearance = value }
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(selected ? Palette.accentSoft : Palette.surfaceMuted)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(selected ? Palette.accent.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func settingActionRow(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        icon: String,
        buttonTitle: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.accent)
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                }
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 6)
            Button(action: action) {
                Text(buttonTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Palette.accentSoft))
                    .fixedSize()
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Data

    private var dataSection: some View {
        settingsCard(title: "資料", icon: "externaldrive.fill") {
            Button {
                showClearConfirmation = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.coral)
                        .frame(width: 26)
                    Text("清除我的資料")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.coral)
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        settingsCard(title: "關於 Reflow", icon: "info.circle") {
            infoRow(title: "版本", value: versionText)

            Divider().overlay(Palette.stroke)

            Button {
                showHelp = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: 26)
                    Text("說明")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.textTertiary)
                }
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
    }

    private func settingsCard<Content: View>(
        title: LocalizedStringKey,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(title, systemImage: icon)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18, corner: 22)
    }

    private func infoRow(title: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.textPrimary)
            Spacer()
            Text(verbatim: value)
                .font(.system(size: 14, weight: .medium).monospacedDigit())
                .foregroundStyle(Palette.textSecondary)
        }
    }

    private var signOutButton: some View {
        Button {
            showSignOutConfirmation = true
        } label: {
            Label("登出", systemImage: "rectangle.portrait.and.arrow.right")
        }
        .buttonStyle(GhostButtonStyle(tint: Palette.coral))
    }

    // MARK: - Actions

    private func clearData() {
        do {
            let email = ownerEmail
            let taskDescriptor = FetchDescriptor<FocusTask>(predicate: #Predicate { $0.ownerEmail == email })
            for task in try context.fetch(taskDescriptor) {
                context.delete(task)
            }
            let sessionDescriptor = FetchDescriptor<FocusSession>(predicate: #Predicate { $0.ownerEmail == email })
            for session in try context.fetch(sessionDescriptor) {
                context.delete(session)
            }
            let entryDescriptor = FetchDescriptor<LedgerEntry>(predicate: #Predicate { $0.ownerEmail == email })
            for entry in try context.fetch(entryDescriptor) {
                context.delete(entry)
            }
            let reportDescriptor = FetchDescriptor<WeeklyReport>(predicate: #Predicate { $0.ownerEmail == email })
            for report in try context.fetch(reportDescriptor) {
                context.delete(report)
            }
            selectedTaskID = ""
            try context.save()
            message = String(localized: "已清除你的紀錄（含任務），帳號保留。")
        } catch {
            message = error.localizedDescription
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
