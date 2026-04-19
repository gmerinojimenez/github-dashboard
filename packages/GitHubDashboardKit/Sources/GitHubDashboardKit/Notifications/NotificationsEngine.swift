import Foundation
#if canImport(UserNotifications)
import UserNotifications
#endif

public protocol NotificationPresenter: Sendable {
    func present(title: String, body: String, threadId: String, userInfo: [String: String]) async
}

public actor NotificationsEngine: EventSink {
    private let presenter: NotificationPresenter

    public init(presenter: NotificationPresenter) {
        self.presenter = presenter
    }

    public func handle(_ events: [NotifiableEvent]) async {
        for event in events {
            let (title, body) = Self.message(for: event)
            var info: [String: String] = ["prId": event.prId, "kind": event.kind.rawValue]
            switch event {
            case let .newComment(_, _, _, author):
                if let author { info["author"] = author }
            case let .ciFailed(_, _, _, check), let .postMergeCIFailed(_, _, _, check):
                info["check"] = check
            default:
                break
            }
            await presenter.present(title: title, body: body, threadId: event.prId, userInfo: info)
        }
    }

    static func message(for event: NotifiableEvent) -> (String, String) {
        switch event {
        case let .newComment(_, title, repo, author):
            let who = author.map { "@\($0) " } ?? ""
            return ("\(repo) — new comment", "\(who)commented on \(title)")
        case let .ciFailed(_, title, repo, check):
            return ("\(repo) — CI failed", "\(check) failed on \(title)")
        case let .reviewRequested(_, title, repo):
            return ("\(repo) — review requested", title)
        case let .prMerged(_, title, repo):
            return ("\(repo) — merged", title)
        case let .postMergeCIFailed(_, title, repo, check):
            return ("\(repo) — post-merge CI failed", "\(check) failed on \(title)")
        }
    }
}

#if canImport(UserNotifications)
public final class UserNotificationPresenter: NotificationPresenter {
    public init() {}

    public func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }

    public func present(title: String, body: String, threadId: String, userInfo: [String: String]) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.threadIdentifier = threadId
        content.userInfo = userInfo
        let request = UNNotificationRequest(
            identifier: "\(threadId)-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }
}
#endif
