import Foundation
import UserNotifications
import NemoCore

/// Local notifications (Phase 5): the morning summary, evening habits, and news from the shared
/// household. Everything is planned on the phone; `NotificationPlanner` decides what and when.
@MainActor
enum NotificationScheduler {
    private static let center = UNUserNotificationCenter.current()
    private static var pending: Task<Void, Never>?

    /// Asks once; later calls just return the current answer.
    @discardableResult
    static func requestPermission() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    /// Replaces the planned notifications for the next week. Called after every change, so it
    /// waits a moment and only the last call of a burst does the work.
    static func reschedule(planner: Planner, settings: NotificationSettings, today: LocalDate, memberID: UUID?,
                           shopping: [ShoppingItem] = [], occasions: [Occasion] = [], weeklyReport: Bool = true,
                           goals: [Goal] = [], checkups: [CheckupNotice] = []) {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            let now = Calendar.current.dateComponents([.hour, .minute], from: Date())
            let plan = NotificationPlanner.plan(planner: planner, settings: settings, today: today,
                                                now: TimeOfDay(now.hour ?? 0, now.minute ?? 0), memberID: memberID,
                                                shopping: shopping, occasions: occasions, weeklyReport: weeklyReport,
                                                goals: goals, checkups: checkups)
            let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix("nemo-plan-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for item in plan {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default
                content.threadIdentifier = item.thread
                if let goalID = item.goalID {
                    content.categoryIdentifier = GoalNotification.category
                    content.userInfo = ["goalID": goalID.uuidString]
                }
                var when = DateComponents()
                when.year = item.day.year
                when.month = item.day.month
                when.day = item.day.day
                when.hour = item.time.hour
                when.minute = item.time.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            }
        }
    }

    /// Shows household news right away ("Matěj vynesl koš").
    static func post(_ items: [HouseholdNews.Item]) {
        for item in items.prefix(5) {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = item.quiet ? nil : .default
            if item.quiet { content.interruptionLevel = .passive }
            content.threadIdentifier = "household"
            center.add(UNNotificationRequest(identifier: "nemo-news-\(UUID().uuidString)", content: content, trigger: nil))
        }
    }
}

/// A goal's check-in right from the notification: long press shows quick moods.
enum GoalNotification {
    static let category = "goal-checkin"
    static let moods: [(id: String, title: String, mood: Int)] = [
        ("goal-mood-5", "🤩 Skvěle", 5),
        ("goal-mood-4", "🙂 Dobře", 4),
        ("goal-mood-3", "😐 Jde to", 3),
        ("goal-mood-2", "😕 Nic moc", 2),
    ]

    /// Answers that arrived before the app's store was ready; applied by `AppStore.applyPendingGoalAnswers`.
    /// Kept in UserDefaults: a quick answer can arrive while the app isn't running at all.
    static var pending: [UUID: Int] {
        get {
            let raw = UserDefaults.standard.dictionary(forKey: "goalPendingMoods") as? [String: Int] ?? [:]
            return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in UUID(uuidString: key).map { ($0, value) } })
        }
        set {
            UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.uuidString, $0.value) }),
                                      forKey: "goalPendingMoods")
        }
    }
    static var pendingOpen: UUID?

    static func register() {
        let actions = moods.map { UNNotificationAction(identifier: $0.id, title: $0.title, options: []) }
        let category = UNNotificationCategory(identifier: category, actions: actions, intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }
}
