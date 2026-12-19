import SwiftUI

/// 設定頁的「說明」：把 AI、資料、點數規則與免責聲明集中放在這裡，
/// 讓設定主畫面只留下真正需要操作的項目。
struct HelpSheet: View {
    let aiEnabled: Bool

    @Environment(\.dismiss) private var dismiss

    private let aiFeatures: [(String, LocalizedStringKey)] = [
        ("sparkles", "回歸卡整理"),
        ("text.bubble.fill", "一句話記帳"),
        ("wind", "回神小語"),
        ("doc.text.fill", "每週帳單")
    ]

    private let pointRules: [(title: LocalizedStringKey, detail: LocalizedStringKey, tint: Color)] = [
        ("深度專注", "每分鐘 +1 點（中斷期間不計）", Palette.mint),
        ("成功回神", "每次 +15 點", Palette.mint),
        ("中斷損失", "每 30 秒 −1 點（最少 −2 點）", Palette.coral),
        ("手動記帳", "每分鐘 1 點（最少 1 點）", Palette.coral),
        ("休息", "不計點", Palette.textSecondary)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                Palette.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        aiCard
                        dataCard
                        pointsCard
                        disclaimerCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 36)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("說明")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("關閉") { dismiss() }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - AI

    private var aiCard: some View {
        helpCard(title: "AI 功能", icon: "sparkles") {
            PillLabel(
                text: aiEnabled ? "Gemini 已啟用" : "離線模式",
                tint: aiEnabled ? Palette.mint : Palette.gold
            )

            Text(aiEnabled
                 ? "Reflow 已內建 Gemini（\(BuiltInConfig.geminiModel)），第一次開啟就能直接使用，不需要輸入或設定 API Key。"
                 : "此版本未內建 Gemini Key，AI 功能會自動使用離線規則，App 仍可完整使用。")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 8) {
                ForEach(aiFeatures, id: \.0) { item in
                    HStack(spacing: 10) {
                        Image(systemName: item.0)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(aiEnabled ? Palette.accent : Palette.textTertiary)
                            .frame(width: 22)
                        Text(item.1)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                        Image(systemName: aiEnabled ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(aiEnabled ? Palette.mint : Palette.textTertiary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Palette.surfaceMuted)
                    )
                }
            }

            helpNote(
                icon: "lock.shield.fill",
                text: aiEnabled
                    ? "Key 由開發者內建於 App 中，不會顯示在介面。只有在你按下 AI 功能時，才會把必要文字或匿名統計送到 Gemini；其餘時間全離線運作。"
                    : "尚未有可用 Key 時，回歸卡、記帳分類、回神小語與每週帳單全部由本機規則產生，不會連網。"
            )

            Text("網路不通、逾時或額度用完時，四項功能會自動改用離線規則，App 仍可完整使用。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Data & privacy

    private var dataCard: some View {
        helpCard(title: "資料與隱私", icon: "lock.shield") {
            helpNote(icon: "iphone", text: "所有紀錄都只儲存在這台裝置，沒有雲端同步。")
            helpNote(icon: "person.crop.circle", text: "每次重新開啟 App 都會回到登入頁；登入同一個帳號就能看到原本的資料。")
            helpNote(icon: "trash", text: "清除資料會刪除任務、專注、中斷、帳本與帳單，帳號會保留，且無法復原。")
        }
    }

    // MARK: - Points

    private var pointsCard: some View {
        helpCard(title: "注意力點數", icon: "sum") {
            VStack(spacing: 0) {
                ForEach(Array(pointRules.enumerated()), id: \.offset) { index, rule in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(rule.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Palette.textPrimary)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 8)
                        Text(rule.detail)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(rule.tint)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 11)

                    if index < pointRules.count - 1 {
                        Divider().overlay(Palette.stroke)
                    }
                }
            }
        }
    }

    // MARK: - Disclaimer

    private var disclaimerCard: some View {
        helpCard(title: "免責聲明", icon: "exclamationmark.triangle") {
            Text("Reflow 不是醫療或心理治療服務，不會診斷 ADHD 或任何身心狀況；點數只是幫助你觀察節奏的比喻。如果分心或情緒持續造成困擾，請尋求專業協助。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Building blocks

    private func helpCard<Content: View>(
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

    private func helpNote(icon: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Palette.accent)
                .frame(width: 20)
                .padding(.top, 1)
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
