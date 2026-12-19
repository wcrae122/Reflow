import Foundation
import UserNotifications

/// 專注與休息結束時的本機通知。計時本身以時間戳計算，通知只是提醒。
enum FocusNotifications {
    private static let endIdentifier = "reflow.focus.end"
    private static let breakIdentifier = "reflow.break.end"

    static func scheduleEnd(for session: FocusSession) {
        let plannedEnd = session.startedAt.addingTimeInterval(TimeInterval(session.plannedMinutes * 60))
        schedule(
            identifier: endIdentifier,
            title: String(localized: "專注時間到了"),
            body: String(localized: "回到 Reflow，記下這次完成了什麼。"),
            fireDate: plannedEnd
        )
    }

    static func scheduleBreak(minutes: Int) {
        schedule(
            identifier: breakIdentifier,
            title: String(localized: "休息時間到了"),
            body: String(localized: "準備好再回到 Reflow，開始下一段專注。"),
            fireDate: Date().addingTimeInterval(TimeInterval(minutes * 60))
        )
    }

    static func cancelEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [endIdentifier])
    }

    static func cancelBreak() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [breakIdentifier])
    }

    private static func schedule(identifier: String, title: String, body: String, fireDate: Date) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default

            let fire = max(Date().addingTimeInterval(2), fireDate)
            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: fire
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            center.add(request)
        }
    }
}
