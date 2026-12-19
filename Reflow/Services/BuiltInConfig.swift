import Foundation

/// App 內建的 Gemini 設定。
///
/// 金鑰不存放在原始碼或版本控制中：
/// 請在本機建立 `Reflow/Services/Secrets.plist`（已列入 `.gitignore`）：
///
///     <key>GEMINI_API_KEY</key>
///     <string>你的 Gemini API Key</string>
///
/// 建置時會被打包進 App，第一次開啟即以 Gemini 模式運作；
/// 若檔案不存在或字串為空，App 會自動使用離線規則，功能仍可完整使用。
enum BuiltInConfig {
    /// 使用的 Gemini 模型。
    static let geminiModel = "gemini-2.5-flash"

    /// 從本機 Secrets.plist 讀取 Gemini API Key；不存在時回傳空字串。
    static var geminiAPIKey: String {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let key = plist["GEMINI_API_KEY"] as? String else {
            return ""
        }
        return key
    }

    /// 實際可用的 Key（移除空白後非空才算有效）。
    static var geminiKey: String {
        geminiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var hasGeminiKey: Bool {
        !geminiKey.isEmpty
    }
}
