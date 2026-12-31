import SwiftUI
import UserNotifications

/// What drops down when your time is up: how long you studied, what it was, and a tap that leads straight to saving it.
@MainActor
enum BellNotice {
    /// The time is up; and the bell after which the clock goes on by itself.
    nonisolated static let category = "slidepace.bell", past = "slidepace.bell.past"

    static func content(title: String, body: String, stage: SessionStage, category: String?, sound: AlarmTune?) -> UNMutableNotificationContent {
        let n = UNMutableNotificationContent()
        n.title = title
        n.subtitle = Lang.line([stage.subject, stage.lesson].filter { !$0.isEmpty })
        n.body = body
        if let sound { n.sound = UNNotificationSound(named: UNNotificationSoundName(sound.resource + ".wav")) }
        n.interruptionLevel = .timeSensitive
        n.relevanceScore = 1
        n.threadIdentifier = Self.category
        if let category { n.categoryIdentifier = category }
        return n
    }

    /// Its buttons.
    static func know() {
        let save = UNNotificationAction(identifier: "save", title: Lang.t("Save it"), options: [.foreground])
        let longer = UNNotificationAction(identifier: "longer", title: Lang.t("15 more minutes"), options: [])
        Notices.know(UNNotificationCategory(identifier: category, actions: [save, longer], intentIdentifiers: []))
        Notices.know(UNNotificationCategory(identifier: past, actions: [save], intentIdentifiers: []))
    }
}

/// Whether anything can reach you outside the app at all. If notifications were turned off, the study screen and the settings say so.
@MainActor
final class NoticePermission: ObservableObject {
    static let shared = NoticePermission()
    @Published private(set) var isOff = false

    func look() async {
        if LaunchOptions.isUITest && !LaunchOptions.realNotices { isOff = LaunchOptions.arguments.contains("-noticesOff"); return }
        let s = await UNUserNotificationCenter.current().notificationSettings()
        isOff = s.authorizationStatus == .denied || (s.authorizationStatus == .authorized && s.alertSetting == .disabled)
    }
    func turnOn() { if let u = URL(string: UIApplication.openNotificationSettingsURLString) { UIApplication.shared.open(u) } }
}

/// "Notifications are off", with the way to the switch.
struct NoticesOffRow: View {
    @ObservedObject private var permission = NoticePermission.shared
    @Environment(\.theme) private var theme
    var body: some View {
        if permission.isOff {
            Button { permission.turnOn() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "bell.slash.fill").foregroundStyle(ChallengesPanel.gold)
                    Text("Notifications are off, so nothing tells you outside the app that your time is up.").foregroundStyle(.primary).multilineTextAlignment(.leading)
                    Text("Turn on").fontWeight(.bold).foregroundStyle(theme.accent)
                }
                .font(.footnote)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("noticesOff")
        }
    }
}
