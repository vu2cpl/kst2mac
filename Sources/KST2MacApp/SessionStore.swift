import SwiftUI
import Combine

/// Owns the chat sessions; windows only *display* them.
///
/// This exists so a pane can be torn out into its own window, or docked
/// back, without dropping its connection. If a window owned its
/// `AppModel`, moving the pane would destroy and recreate it — logging
/// out of the room and back in, losing the scrollback and spending two of
/// the operator's one-per-minute command slots.
///
/// So sessions live here, keyed by id, and a window holds nothing but a
/// list of ids. Floating a pane is then a list operation: drop the id
/// from one window, hand it to another, and the TCP connection never
/// notices.
@MainActor
final class SessionStore: ObservableObject {

    static let shared = SessionStore()
    private init() {}

    @Published private var models: [UUID: AppModel] = [:]

    /// Window-wide summary of the sessions.
    ///
    /// A window observes *this store*, not the individual models, so a
    /// model's own `@Published` changes never reach it — which is why the
    /// callsign in the header stayed amber after a pane connected. The
    /// store subscribes to each session and republishes the aggregate.
    @Published private(set) var anyConnected = false
    @Published private(set) var connectedRooms: [String] = []
    @Published private(set) var clock = ""

    private var watchers: [UUID: AnyCancellable] = [:]

    /// Sessions in the order they were created, so adopted panes keep
    /// their old top-to-bottom order.
    private var order: [UUID] = []

    /// Which sessions each open window is showing, keyed by a token the
    /// window makes for itself.
    ///
    /// Needed because closing a window does not end its sessions: they
    /// live here, not in the window. Before 1.1.4 nothing tracked that,
    /// so a closed window's panes stayed logged in to ON4KST with nothing
    /// on screen to show or stop them, and the next window opened with a
    /// fresh, disconnected pane that read as "logged out". Worse, each
    /// hidden login used one of the few sessions ON4KST allows a
    /// callsign, so the server began resetting connections and the
    /// reconnect logic and the hidden sessions knocked each other off.
    private var shown: [UUID: [UUID]] = [:]

    /// The session for `id`, created on first use. Creating on demand is
    /// what lets a window be restored from ids alone.
    func model(for id: UUID) -> AppModel {
        if let existing = models[id] { return existing }
        let created = AppModel()
        models[id] = created
        order.append(id)
        watchers[id] = Publishers.MergeMany(
            created.$isInChat.map { _ in () }.eraseToAnyPublisher(),
            created.$room.map { _ in () }.eraseToAnyPublisher(),
            created.$serverTime.map { _ in () }.eraseToAnyPublisher()
        )
        .receive(on: RunLoop.main)
        .sink { [weak self] in self?.refreshSummary() }
        return created
    }

    private func refreshSummary() {
        let live = models.values.filter(\.isInChat)
        anyConnected = !live.isEmpty
        connectedRooms = live.map(\.room.title).sorted()
        clock = models.values
            .compactMap { $0.serverTime.isEmpty ? nil : $0.serverTime }
            .sorted()
            .last ?? ""
    }

    func newSession() -> UUID {
        let id = UUID()
        _ = model(for: id)
        return id
    }

    /// Closes a session for good. Only call when the pane is being
    /// removed, never when it is merely moving between windows.
    func discard(_ id: UUID) {
        models[id]?.disconnect()
        models.removeValue(forKey: id)
        order.removeAll { $0 == id }
        watchers.removeValue(forKey: id)
        refreshSummary()
    }

    func exists(_ id: UUID) -> Bool { models[id] != nil }

    // MARK: - Windows

    /// A window reports the panes it is showing, whenever they change.
    func show(_ ids: [UUID], in window: UUID) {
        shown[window] = ids
    }

    /// A window has closed. Its live sessions stay connected, waiting for
    /// the next window to adopt them; sessions that were never connected
    /// (or that the operator disconnected) are dropped, so closed windows
    /// leave nothing behind.
    func windowClosed(_ window: UUID) {
        guard let ids = shown.removeValue(forKey: window) else { return }
        let elsewhere = Set(shown.values.joined())
        for id in ids where !elsewhere.contains(id) {
            if let model = models[id], !model.isConnected {
                discard(id)
            }
        }
    }

    /// Live sessions no window is showing — left behind by a closed
    /// window. A new window takes them instead of starting a fresh,
    /// disconnected pane, so clicking the Dock icon after closing the
    /// window brings the chats back exactly as they were.
    func adoptOrphans() -> [UUID] {
        let visible = Set(shown.values.joined())
        return order.filter { id in
            !visible.contains(id) && (models[id]?.isConnected ?? false)
        }
    }

    /// Ask every connected session to turn spots on — used when the relay
    /// is switched on while panes are already in a chat.
    func enableSpotsEverywhere() {
        for model in models.values where model.isInChat {
            model.enableSpots()
        }
    }
}
