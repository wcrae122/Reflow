import SwiftData
import SwiftUI
import TipKit

/// 帳本面板（放在「統計 → 帳本」裡）：一眼看到今天結餘，接著是最重要的「記一筆」。
struct LedgerPanel: View {
    let ownerEmail: String
    @Binding var quickAddRequest: QuickAddRequest?

    @Environment(\.modelContext) private var context
    @Query private var entries: [LedgerEntry]

    @State private var filter: Filter = .all
    @State private var deleteErrorMessage: String?

    enum Filter: String, CaseIterable, Identifiable {
        case all, deposit, withdrawal

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: String(localized: "全部")
            case .deposit: String(localized: "存入")
            case .withdrawal: String(localized: "支出")
            }
        }
    }

    init(ownerEmail: String, quickAddRequest: Binding<QuickAddRequest?>) {
        self.ownerEmail = ownerEmail
        _quickAddRequest = quickAddRequest
        let email = ownerEmail
        _entries = Query(
            filter: #Predicate<LedgerEntry> { $0.ownerEmail == email },
            sort: [SortDescriptor(\LedgerEntry.timestamp, order: .reverse)]
        )
    }

    private var todayEntries: [LedgerEntry] {
        StatsBuilder.entries(entries, on: Date())
    }

    private var todayTotals: (deposits: Int, withdrawals: Int, balance: Int) {
        StatsBuilder.totals(todayEntries)
    }

    private var filteredEntries: [LedgerEntry] {
        switch filter {
        case .all: entries
        case .deposit: entries.filter { $0.kind == .deposit }
        case .withdrawal: entries.filter { $0.kind == .withdrawal }
        }
    }

    private var groupedDays: [DayGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredEntries) { calendar.startOfDay(for: $0.timestamp) }
        return grouped
            .map { DayGroup(date: $0.key, items: $0.value.sorted { $0.timestamp > $1.timestamp }) }
            .sorted { $0.date > $1.date }
    }

    private var balanceText: String {
        let value = todayTotals.balance
        return value >= 0 ? "+\(value)" : "−\(abs(value))"
    }

    private var balanceTint: Color {
        todayTotals.balance >= 0 ? Palette.mint : Palette.coral
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            balanceCard
            filterRow

            if filteredEntries.isEmpty {
                emptyState
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(groupedDays) { group in
                        daySection(group)
                    }
                }
            }
        }
        .alert("無法刪除", isPresented: Binding(
            get: { deleteErrorMessage != nil },
            set: { if !$0 { deleteErrorMessage = nil } }
        )) {
            Button("好") { deleteErrorMessage = nil }
        } message: {
            Text(deleteErrorMessage ?? "")
        }
    }

    // MARK: - Today

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("今日結餘")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textSecondary)
                Spacer()
                Text("今天 \(todayEntries.count) 筆")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textTertiary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: balanceText)
                    .font(.system(size: 54, weight: .bold).monospacedDigit())
                    .foregroundStyle(balanceTint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("點")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Palette.textSecondary)
            }

            HStack(spacing: 10) {
                miniStat(title: "今日存入", value: "+\(todayTotals.deposits)", icon: "arrow.down.circle.fill", tint: Palette.mint)
                miniStat(title: "今日支出", value: "−\(todayTotals.withdrawals)", icon: "arrow.up.circle.fill", tint: Palette.coral)
            }

            VStack(spacing: 9) {
                Button {
                    quickAddRequest = QuickAddRequest(text: "", mode: .sentence)
                } label: {
                    Label("用一句話記一筆", systemImage: "text.bubble.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .popoverTip(entries.isEmpty ? QuickAddTip() : nil, arrowEdge: .top)

                Text("例如「剛剛滑了 20 分鐘 IG」，Gemini 會自動分類並算好點數。")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 2)
        }
        .card(padding: 20, corner: 22)
    }

    private func miniStat(title: LocalizedStringKey, value: String, icon: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                Text(verbatim: value)
                    .font(.system(size: 20, weight: .bold).monospacedDigit())
                    .foregroundStyle(tint)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Palette.surfaceMuted)
        )
    }

    // MARK: - Filter + list

    private var filterRow: some View {
        HStack(spacing: 8) {
            ForEach(Filter.allCases) { item in
                let selected = filter == item
                let count = count(for: item)
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { filter = item }
                } label: {
                    HStack(spacing: 5) {
                        Text(item.title)
                        Text(verbatim: "\(count)")
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .opacity(0.75)
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selected ? Palette.onAccent : Palette.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(selected ? Palette.accent : Palette.surface)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(selected ? Color.clear : Palette.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
    }

    private func count(for item: Filter) -> Int {
        switch item {
        case .all: entries.count
        case .deposit: entries.filter { $0.kind == .deposit }.count
        case .withdrawal: entries.filter { $0.kind == .withdrawal }.count
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: entries.isEmpty ? "book.closed.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Palette.accent)
            Text(entries.isEmpty ? "帳本還是空的" : "這個分類還沒有紀錄")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Palette.textPrimary)
            Text(entries.isEmpty
                 ? "按上面的「用一句話記一筆」，試著輸入「剛剛滑了 20 分鐘 IG」，或手動挑一個分類。"
                 : "切換到「全部」看看其他注意力收支。")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 22, corner: 22)
    }

    private func daySection(_ group: DayGroup) -> some View {
        let totals = StatsBuilder.totals(group.items)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(dayTitle(group.date))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Palette.textSecondary)
                Spacer()
                Text("結餘 \(totals.balance >= 0 ? "+" : "−")\(abs(totals.balance))")
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .foregroundStyle(totals.balance >= 0 ? Palette.mint : Palette.coral)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                let items = group.items
                ForEach(Array(items.enumerated()), id: \.element.id) { index, entry in
                    LedgerRow(entry: entry)
                        .contextMenu {
                            Button(role: .destructive) {
                                delete(entry)
                            } label: {
                                Label("刪除", systemImage: "trash")
                            }
                        }
                    if index < items.count - 1 {
                        Divider()
                            .overlay(Palette.stroke)
                            .padding(.leading, 62)
                    }
                }
            }
            .card(padding: 4, corner: 20)
        }
    }

    private func dayTitle(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return String(localized: "今天") }
        if calendar.isDateInYesterday(date) { return String(localized: "昨天") }
        return date.formatted(.dateTime.month().day().weekday(.wide))
    }

    private func delete(_ entry: LedgerEntry) {
        context.delete(entry)
        do {
            try context.save()
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
    }
}

struct QuickAddRequest: Identifiable {
    let id = UUID()
    var text: String = ""
    var mode: QuickAddSheet.Mode = .sentence
}

struct DayGroup: Identifiable {
    let date: Date
    let items: [LedgerEntry]

    var id: Date { date }
}

/// 帳本列表的一列。
struct LedgerRow: View {
    let entry: LedgerEntry

    private var pointsText: String {
        entry.kind == .deposit ? "+\(entry.points)" : "−\(entry.points)"
    }

    private var sourceTitle: String {
        switch entry.source {
        case .session: String(localized: "專注")
        case .recovery: String(localized: "回神")
        case .manual: String(localized: "手動")
        case .parsed: String(localized: "一句話")
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(entry.category.softTint)
                    .frame(width: 42, height: 42)
                Image(systemName: entry.category.symbol)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(entry.category.tint)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.category.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.textPrimary)
                if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                }
                HStack(spacing: 4) {
                    Text(entry.timestamp.formatted(.dateTime.hour().minute()))
                    if entry.minutes > 0 {
                        Text(verbatim: "·")
                        Text("\(entry.minutes) 分鐘")
                    }
                    Text(verbatim: "·")
                    Text(sourceTitle)
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Palette.textTertiary)
            }

            Spacer(minLength: 6)

            Text(verbatim: pointsText)
                .font(.system(size: 19, weight: .bold).monospacedDigit())
                .foregroundStyle(entry.kind.tint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 11)
    }
}
