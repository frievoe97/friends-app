import SwiftUI
import SwiftData
import UserNotifications
import UIKit

/// Application delegate responsible for notification delegate wiring.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Configures notification center delegation at app launch.
    ///
    /// - Parameters:
    ///   - application: The running application instance.
    ///   - launchOptions: Optional launch metadata provided by the system.
    /// - Returns: `true` when launch setup succeeds.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Defines presentation behavior for notifications while app is in foreground.
    ///
    /// - Parameters:
    ///   - center: The notification center delivering the notification.
    ///   - notification: The notification to present.
    ///   - completionHandler: Callback that receives selected presentation options.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
}

/// Main application entry point and root model container bootstrap.
@main
struct FriendsAppApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// Shared persistent SwiftData container for app models.
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([Friend.self, Meeting.self, GiftIdea.self])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    /// Root scene definition for the app.
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
