import SwiftUI
import UIKit

/// Reflow 的簡約配色：暖白紙張與近黑夜墨，加上少量低飽和的重點色。
/// 每個顏色都是動態色，跟隨系統或使用者在「設定 → 外觀」選的淺色／深色。
enum Palette {
    static let background = dynamic(light: 0xF6F5F1, dark: 0x0E1013)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x171A1F)
    static let surfaceMuted = dynamic(light: 0xEFEDE7, dark: 0x20242B)
    static let stroke = dynamic(light: 0xE4E1D9, dark: 0x2B3038)

    static let textPrimary = dynamic(light: 0x1B1D21, dark: 0xF3F5F8)
    static let textSecondary = dynamic(light: 0x636A75, dark: 0xA5ADBA)
    static let textTertiary = dynamic(light: 0x8A909A, dark: 0x7C8593)

    static let accent = dynamic(light: 0x3B5BDB, dark: 0x93A6FF)
    static let accentSoft = dynamic(light: 0xE8EDFC, dark: 0x1D2540)
    static let onAccent = dynamic(light: 0xFFFFFF, dark: 0x0E1118)

    static let mint = dynamic(light: 0x1E9E77, dark: 0x5BD6A8)
    static let mintSoft = dynamic(light: 0xE3F3EC, dark: 0x12261F)

    static let coral = dynamic(light: 0xD2554A, dark: 0xFF8D80)
    static let coralSoft = dynamic(light: 0xFBE8E5, dark: 0x2C1917)

    static let gold = dynamic(light: 0xB0771B, dark: 0xF1C066)
    static let goldSoft = dynamic(light: 0xF8EEDC, dark: 0x2A2114)

    static let violet = dynamic(light: 0x6B56C8, dark: 0xB7A6FF)
    static let violetSoft = dynamic(light: 0xEEEAFB, dark: 0x201B33)

    /// 專注進行中的大面積背景：淺色模式接近白，深色模式是沉穩的墨黑。
    static let focusCanvas = dynamic(light: 0xFBFAF6, dark: 0x0B0D11)
    /// 休息中的大面積背景：淡綠，和專注狀態一眼區分。
    static let breakCanvas = dynamic(light: 0xECF4EE, dark: 0x0C1512)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Typography

/// 全 App 共用的字級：主要內文 17pt、最小說明 13pt，數字用等寬字方便對齊。
enum ReflowType {
    static let pageTitle = Font.system(size: 32, weight: .bold)
    static let section = Font.system(size: 20, weight: .bold)
    static let cardTitle = Font.system(size: 19, weight: .semibold)
    static let label = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 17, weight: .regular)
    static let callout = Font.system(size: 16, weight: .regular)
    static let footnote = Font.system(size: 13, weight: .medium)
    static let value = Font.system(size: 24, weight: .bold).monospacedDigit()
    static let heroValue = Font.system(size: 56, weight: .bold).monospacedDigit()
    static let timer = Font.system(size: 84, weight: .bold).monospacedDigit()
}

// MARK: - Cards

/// 簡約卡片：單一表面色＋細邊框，不用漸層與發光。
struct CardModifier: ViewModifier {
    var padding: CGFloat = 18
    var corner: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func card(padding: CGFloat = 18, corner: CGFloat = 20) -> some View {
        modifier(CardModifier(padding: padding, corner: corner))
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(Palette.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = Palette.textPrimary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(configuration.isPressed ? Palette.surfaceMuted : Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// 柔和的文字型按鈕：淡色底、無邊框，適合次要動作。
struct GhostButtonStyle: ButtonStyle {
    var tint: Color = Palette.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.22 : 0.12))
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Labels & titles

struct CardTitle: View {
    let title: LocalizedStringKey
    var systemImage: String?
    var tint: Color = Palette.accent

    init(_ title: LocalizedStringKey, systemImage: String? = nil, tint: Color = Palette.accent) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
    }

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(ReflowType.cardTitle)
                .foregroundStyle(Palette.textPrimary)
        }
    }
}

/// 頁面開頭的標題與一句說明，讓每頁的目的「一眼可懂」。
struct PageHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(ReflowType.pageTitle)
                .foregroundStyle(Palette.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 區塊標題＋可選的一句說明。
struct SectionHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(ReflowType.section)
                .foregroundStyle(Palette.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
    }
}

/// 小型膠囊標籤。
struct PillLabel: View {
    let text: LocalizedStringKey
    var tint: Color = Palette.accent

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(Capsule().fill(tint.opacity(0.13)))
            .overlay(Capsule().strokeBorder(tint.opacity(0.22), lineWidth: 0.8))
    }
}

// MARK: - Fields

/// 輸入框樣式：淡灰底＋細邊框，淺色與深色模式都清楚可辨。
struct FieldModifier: ViewModifier {
    var corner: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(Palette.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Palette.surfaceMuted)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Palette.stroke, lineWidth: 1)
            )
    }
}

extension View {
    func fieldStyle(corner: CGFloat = 14) -> some View {
        modifier(FieldModifier(corner: corner))
    }
}

/// 統一的輸入框提示文字，比系統預設 placeholder 更清楚。
func fieldPrompt(_ key: LocalizedStringKey) -> Text {
    Text(key).foregroundStyle(Palette.textTertiary)
}

// MARK: - Ledger styling

extension LedgerCategory {
    var displayName: String {
        switch self {
        case .deepFocus: String(localized: "深度專注")
        case .recovery: String(localized: "成功回神")
        case .rest: String(localized: "休息")
        case .walk: String(localized: "散步")
        case .exercise: String(localized: "運動")
        case .sleep: String(localized: "睡眠")
        case .boredom: String(localized: "發呆放空")
        case .interruption: String(localized: "被打斷")
        case .shortVideo: String(localized: "短影音")
        case .taskSwitch: String(localized: "多工切換")
        case .meeting: String(localized: "無效會議")
        case .lateNight: String(localized: "熬夜")
        case .other: String(localized: "其他支出")
        }
    }

    var symbol: String {
        switch self {
        case .deepFocus: "moon.fill"
        case .recovery: "arrow.uturn.backward.circle.fill"
        case .rest: "cup.and.saucer.fill"
        case .walk: "figure.walk"
        case .exercise: "figure.run"
        case .sleep: "bed.double.fill"
        case .boredom: "cloud.fill"
        case .interruption: "bolt.fill"
        case .shortVideo: "play.rectangle.fill"
        case .taskSwitch: "arrow.triangle.2.circlepath"
        case .meeting: "person.2.fill"
        case .lateNight: "moon.zzz.fill"
        case .other: "ellipsis.circle.fill"
        }
    }

    /// 簡約配色只使用少量重點色：藍（專注）、綠（恢復）、黃（休息）、紫（睡眠）、珊瑚（支出）。
    var tint: Color {
        switch self {
        case .deepFocus: Palette.accent
        case .recovery: Palette.mint
        case .rest: Palette.gold
        case .walk: Palette.mint
        case .exercise: Palette.accent
        case .sleep: Palette.violet
        case .boredom: Palette.textSecondary
        case .interruption: Palette.coral
        case .shortVideo: Palette.coral
        case .taskSwitch: Palette.gold
        case .meeting: Palette.coral
        case .lateNight: Palette.violet
        case .other: Palette.textSecondary
        }
    }

    var softTint: Color {
        switch self {
        case .deepFocus, .exercise: Palette.accentSoft
        case .recovery, .walk: Palette.mintSoft
        case .rest: Palette.goldSoft
        case .sleep, .lateNight: Palette.violetSoft
        case .interruption, .shortVideo, .meeting: Palette.coralSoft
        default: Palette.surfaceMuted
        }
    }

    /// 顯示在「快速記一筆」的存入選項。
    static let quickDeposits: [LedgerCategory] = [.walk, .rest, .exercise, .boredom, .sleep]
    /// 顯示在「快速記一筆」的支出選項。
    static let quickWithdrawals: [LedgerCategory] = [.shortVideo, .taskSwitch, .meeting, .lateNight, .other]
}

extension InterruptionReason {
    var displayName: String {
        switch self {
        case .notification: String(localized: "通知跳出")
        case .phoneCall: String(localized: "電話")
        case .someone: String(localized: "有人找我")
        case .selfScroll: String(localized: "自己滑走")
        case .other: String(localized: "其他")
        }
    }

    var symbol: String {
        switch self {
        case .notification: "bell.badge.fill"
        case .phoneCall: "phone.fill"
        case .someone: "person.wave.2.fill"
        case .selfScroll: "hand.tap.fill"
        case .other: "ellipsis.circle.fill"
        }
    }
}

extension LedgerKind {
    var tint: Color { self == .deposit ? Palette.mint : Palette.coral }
    var softTint: Color { self == .deposit ? Palette.mintSoft : Palette.coralSoft }
    var title: String { self == .deposit ? String(localized: "存入") : String(localized: "支出") }
}
