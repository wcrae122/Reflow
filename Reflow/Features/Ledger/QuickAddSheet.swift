import SwiftData
import SwiftUI
import TipKit

/// 兩種記帳方式：一句話自動分類，或手動挑分類。
struct QuickAddSheet: View {
    let ownerEmail: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AIService.self) private var ai

    @State private var mode: Mode
    @State private var text: String
    @State private var parsed: ParsedQuickEntry?
    @State private var isParsing = false
    @State private var parseError: String?
    @State private var category: LedgerCategory = .shortVideo
    @State private var minutes = 20
    @State private var note = ""

    @State private var manualKind: LedgerKind = .deposit
    @State private var manualCategory: LedgerCategory = .walk
    @State private var manualMinutes = 20
    @State private var manualNote = ""

    @FocusState private var textFocused: Bool

    enum Mode: String, CaseIterable, Identifiable {
        case sentence
        case manual

        var id: String { rawValue }

        var title: String {
            switch self {
            case .sentence: String(localized: "一句話記帳")
            case .manual: String(localized: "手動選分類")
            }
        }
    }

    init(ownerEmail: String, initialText: String = "", initialMode: Mode = .sentence) {
        self.ownerEmail = ownerEmail
        _mode = State(initialValue: initialMode)
        _text = State(initialValue: initialText)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        modePicker

                        if mode == .sentence {
                            sentenceSection
                        } else {
                            manualSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 36)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("記一筆注意力")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Palette.background)
        .onAppear {
            if mode == .sentence, !text.isEmpty, parsed == nil, !isParsing {
                Task { await parse() }
            }
        }
    }

    // MARK: - Mode picker

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(Mode.allCases) { item in
                let selected = mode == item
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { mode = item }
                } label: {
                    Text(item.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(selected ? Palette.accent : Palette.textSecondary)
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

    // MARK: - Sentence mode

    private var sentenceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CardTitle("用一句話描述剛剛發生什麼", systemImage: "text.bubble.fill")
                    Spacer(minLength: 4)
                    PillLabel(
                        text: ai.hasAPIKey ? "Gemini" : "離線規則",
                        tint: ai.hasAPIKey ? Palette.accent : Palette.textSecondary
                    )
                }
                Text("例如「剛剛滑了 20 分鐘 IG」、「午睡半小時」、「跟朋友散步 25 分鐘」。")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                TextField("剛剛滑了 20 分鐘 IG", text: $text)
                    .fieldStyle()
                    .focused($textFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        Task { await parse() }
                    }
                Button {
                    Task { await parse() }
                } label: {
                    Group {
                        if isParsing {
                            ProgressView()
                                .controlSize(.small)
                                .tint(Palette.onAccent)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 20, weight: .bold))
                        }
                    }
                    .foregroundStyle(Palette.onAccent)
                    .frame(width: 52, height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Palette.accent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(isParsing)
                .accessibilityLabel(Text("AI 幫我分類"))
            }

            if let parseError {
                Label(parseError, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.coral)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let parsed {
                resultEditor(isOffline: parsed.isOffline)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Palette.accent)
                        .padding(.top, 1)
                    Text("輸入一句話後點右邊的 ✨，Reflow 會判斷是存入還是支出、分類與時間，你再微調就好。")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Palette.surfaceMuted)
                )
            }
        }
    }

    private func resultEditor(isOffline: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(category.softTint)
                        .frame(width: 50, height: 50)
                    Image(systemName: category.symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(category.tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(category.displayName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Palette.textPrimary)
                    Text(isOffline ? "已用離線規則分類，可再微調" : "Gemini 已幫你分類，可再微調")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(verbatim: previewPointsText)
                        .font(.system(size: 28, weight: .bold).monospacedDigit())
                        .foregroundStyle(previewKind.tint)
                    Text("點")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.textTertiary)
                }
            }

            Divider().overlay(Palette.stroke)

            VStack(alignment: .leading, spacing: 8) {
                Text("分類（點一下可以改）")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LedgerCategory.allCases) { item in
                                categoryChip(item, selected: category == item) {
                                    withAnimation(.easeInOut(duration: 0.16)) { category = item }
                                }
                                .id(item)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onAppear {
                        scrollToSelected(proxy, animated: false)
                    }
                    .onChange(of: category) { _, _ in
                        scrollToSelected(proxy, animated: true)
                    }
                }
            }

            minutesRow(minutes: $minutes, tint: previewKind.tint)

            TextField("備註（選填）", text: $note)
                .fieldStyle()

            Button {
                save(kind: previewKind, category: category, minutes: minutes, note: note, source: .parsed)
            } label: {
                Label("記入帳本", systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tint: previewKind == .deposit ? Palette.accent : Palette.coral))
        }
        .card(padding: 16, corner: 22)
    }

    private var previewKind: LedgerKind {
        category.kind
    }

    private var previewPointsText: String {
        let points = AttentionRules.quickPoints(minutes: max(1, minutes))
        return previewKind == .deposit ? "+\(points)" : "−\(points)"
    }

    // MARK: - Manual mode

    private var manualSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                manualKindButton(.deposit)
                manualKindButton(.withdrawal)
            }

            VStack(alignment: .leading, spacing: 14) {
                Text(manualKind == .deposit ? "把注意力存回來" : "注意力花到哪去了？")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Palette.textPrimary)

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(manualCategories) { item in
                        manualCategoryButton(item)
                    }
                }

                Divider().overlay(Palette.stroke)

                minutesRow(minutes: $manualMinutes, tint: manualCategory.tint)

                TextField("備註（選填，例如：滑了 20 分鐘 IG）", text: $manualNote)
                    .fieldStyle()
            }
            .card(padding: 16, corner: 22)

            Button {
                save(kind: manualKind, category: manualCategory, minutes: manualMinutes, note: manualNote, source: .manual)
            } label: {
                Label("記入帳本", systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(PrimaryButtonStyle(tint: manualKind == .deposit ? Palette.accent : Palette.coral))
        }
        .onChange(of: manualKind) { _, newKind in
            let options = newKind == .deposit ? LedgerCategory.quickDeposits : LedgerCategory.quickWithdrawals
            if !options.contains(manualCategory), let first = options.first {
                manualCategory = first
            }
        }
    }

    private var manualCategories: [LedgerCategory] {
        manualKind == .deposit ? LedgerCategory.quickDeposits : LedgerCategory.quickWithdrawals
    }

    private func manualKindButton(_ kind: LedgerKind) -> some View {
        let selected = manualKind == kind
        let tint = kind.tint
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { manualKind = kind }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: kind == .deposit ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                Text(kind.title)
            }
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(selected ? Palette.onAccent : tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? tint : tint.opacity(0.12))
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func manualCategoryButton(_ item: LedgerCategory) -> some View {
        let selected = manualCategory == item
        return Button {
            withAnimation(.easeInOut(duration: 0.16)) { manualCategory = item }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .font(.system(size: 20, weight: .bold))
                Text(item.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(selected ? item.tint : Palette.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(selected ? item.softTint : Palette.surfaceMuted)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? item.tint.opacity(0.7) : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Shared controls

    private func categoryChip(_ item: LedgerCategory, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: item.symbol)
                    .font(.system(size: 13, weight: .bold))
                Text(item.displayName)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(selected ? Palette.onAccent : item.tint)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(selected ? item.tint : item.softTint)
            )
            .overlay(
                Capsule()
                    .strokeBorder(selected ? Color.clear : item.tint.opacity(0.28), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func minutesRow(minutes value: Binding<Int>, tint: Color) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("時間")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                Text("每分鐘 1 點，最少 1 點")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
            }
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                stepperButton(icon: "minus", tint: tint) {
                    value.wrappedValue = max(1, value.wrappedValue - 5)
                }
                Text("\(value.wrappedValue) 分鐘")
                    .font(.system(size: 17, weight: .bold).monospacedDigit())
                    .foregroundStyle(Palette.textPrimary)
                    .frame(minWidth: 82)
                    .contentTransition(.numericText())
                stepperButton(icon: "plus", tint: tint) {
                    value.wrappedValue = min(600, value.wrappedValue + 5)
                }
            }
        }
    }

    private func stepperButton(icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .background(Circle().fill(tint.opacity(0.14)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(icon == "plus" ? "增加 5 分鐘" : "減少 5 分鐘"))
    }

    // MARK: - Logic

    private func scrollToSelected(_ proxy: ScrollViewProxy, animated: Bool) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            if animated {
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(category, anchor: .center)
                }
            } else {
                proxy.scrollTo(category, anchor: .center)
            }
        }
    }

    @MainActor
    private func parse() async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            withAnimation { parseError = String(localized: "先輸入一句話，例如「剛剛滑了 20 分鐘 IG」。") }
            return
        }
        isParsing = true
        parseError = nil
        textFocused = false

        let result = await ai.parseQuickEntry(trimmed)
        withAnimation(.easeInOut(duration: 0.22)) {
            parsed = result
            category = result.category
            minutes = min(600, max(1, result.minutes))
            note = result.note
            isParsing = false
        }
    }

    private func save(kind: LedgerKind, category: LedgerCategory, minutes: Int, note: String, source: EntrySource) {
        QuickAddTip().invalidate(reason: .actionPerformed)
        let entry = LedgerEntry(
            ownerEmail: ownerEmail,
            kind: kind,
            category: category,
            points: AttentionRules.quickPoints(minutes: minutes),
            minutes: minutes,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            timestamp: Date(),
            source: source
        )
        context.insert(entry)
        try? context.save()
        dismiss()
    }
}
