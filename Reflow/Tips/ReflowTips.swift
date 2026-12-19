import SwiftUI
import TipKit

/// TipKit 的共用參數，由各畫面依目前資料更新。
enum ReflowTips {
    @Parameter static var hasCompletedSession: Bool = false
    @Parameter static var hasAnyEntry: Bool = false
    @Parameter static var hasWeeklyReport: Bool = false
}

/// 第一次使用時，提示開始前先寫回歸卡。
struct ReturnCardTip: Tip {
    var title: Text { Text("先寫一張回歸卡") }
    var message: Text? {
        Text("開始前用一句話記下「我做到哪、下一步是什麼」。被打斷時，它會帶你回來。")
    }
    var image: Image? { Image(systemName: "moon.stars.fill") }

    var rules: [Rule] {
        #Rule(ReflowTips.$hasCompletedSession) { $0 == false }
    }
}

/// 有專注紀錄但還沒產生週帳單時，提示可以去洞察頁產生。
struct WeeklyReportTip: Tip {
    var title: Text { Text("來看看這週的注意力帳單") }
    var message: Text? {
        Text("根據專注、中斷與收支，整理出下週可以試的一個小實驗。")
    }
    var image: Image? { Image(systemName: "sparkles") }

    var rules: [Rule] {
        #Rule(ReflowTips.$hasCompletedSession) { $0 == true }
        #Rule(ReflowTips.$hasWeeklyReport) { $0 == false }
    }
}

/// 帳本還沒有任何紀錄時，提示可以輸入一句話。
struct QuickAddTip: Tip {
    var title: Text { Text("用一句話記一筆") }
    var message: Text? {
        Text("試著輸入「剛剛滑了 20 分鐘 IG」，Reflow 會自動分類成注意力支出。")
    }
    var image: Image? { Image(systemName: "text.bubble.fill") }

    var rules: [Rule] {
        #Rule(ReflowTips.$hasAnyEntry) { $0 == false }
    }
}
