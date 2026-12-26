import SwiftUI
import SwiftData
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    private let notificationDelegate = NotificationDelegate()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = notificationDelegate
        return true
    }
}

@main
struct ChorokChaekjangApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var router = AppRouter.shared
    @State private var lock = AppLock()

    let container: ModelContainer = {
        let schema = Schema([Plant.self, Entry.self, Letter.self, Book.self])
        // iCloud 동기화는 쓰지 않아요. 사진·한 줄·편지 원문은 이 앱의 저장 공간 안에만 있어요.
        // (위젯은 데이터베이스를 읽지 않고 작은 요약과 사진 한 장만 읽어요.)
        // 기획서에 맞춰 구조가 바뀌어서, 이전 버전과 다른 저장 파일을 써요.
        let config = ModelConfiguration("ChorokShelf",
                                        schema: schema,
                                        isStoredInMemoryOnly: false,
                                        groupContainer: .none,
                                        cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("데이터 저장소를 열 수 없어요: \(error)")
        }                   
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .environment(lock)
                .tint(Palette.brand)
        }
        .modelContainer(container)
    }
}
