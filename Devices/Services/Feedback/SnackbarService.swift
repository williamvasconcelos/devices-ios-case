import Foundation

struct SnackbarMessage: Equatable, Identifiable, Sendable {
    enum Style: Sendable { case success, error }
    let id: Int
    let text: String
    let style: Style
}

/// Shows one message at a time at the bottom of the screen; a new message replaces the current one, and each
/// message hides itself after `duration`. Observed by `SnackbarHost`.
@MainActor
final class SnackbarService: ObservableObject, SnackbarServiceProtocol {
    @Published private(set) var current: SnackbarMessage?
    private let duration: Duration
    private let clock: ClockProtocol
    private var nextID = 0
    /// The pending auto-dismiss. Exposed to tests so they can await it instead of waiting for real time.
    private(set) var dismissTask: Task<Void, Never>?

    init(duration: Duration = .seconds(3), clock: ClockProtocol = SystemClock()) {
        self.duration = duration
        self.clock = clock
    }

    func success(_ text: String) {
        show(text, style: .success)
    }

    func error(_ text: String) {
        show(text, style: .error)
    }

    func dismiss() {
        dismissTask?.cancel()
        current = nil
    }

    private func show(_ text: String, style: SnackbarMessage.Style) {
        dismissTask?.cancel()
        nextID += 1
        let message = SnackbarMessage(id: nextID, text: text, style: style)
        current = message
        dismissTask = Task { [weak self, clock, duration] in
            try? await clock.sleep(for: duration)
            guard !Task.isCancelled, self?.current?.id == message.id else { return }
            self?.current = nil
        }
    }
}
