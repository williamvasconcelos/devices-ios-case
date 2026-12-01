import Foundation
import UIKit

/// Shows one message at a time at the bottom of the screen; a new message replaces the current one, and each
/// message hides itself after `duration`. Observed by `SnackbarHost`.
///
/// With VoiceOver on, messages stay longer (`accessibleDuration`): VoiceOver reads them out, and someone
/// navigating by swipes needs time to reach one before it goes away. A tap still dismisses them right away.
@MainActor
final class SnackbarService: ObservableObject, SnackbarServiceProtocol {
    @Published private(set) var current: SnackbarMessage?
    private let duration: Duration
    private let accessibleDuration: Duration
    private let clock: ClockProtocol
    private let isVoiceOverRunning: @MainActor () -> Bool
    private var nextID = 0
    /// The pending auto-dismiss. Exposed to tests so they can await it instead of waiting for real time.
    private(set) var dismissTask: Task<Void, Never>?

    init(
        duration: Duration = .seconds(3),
        accessibleDuration: Duration = .seconds(10),
        clock: ClockProtocol = SystemClock(),
        isVoiceOverRunning: @escaping @MainActor () -> Bool = { UIAccessibility.isVoiceOverRunning }
    ) {
        self.duration = duration
        self.accessibleDuration = accessibleDuration
        self.clock = clock
        self.isVoiceOverRunning = isVoiceOverRunning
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

    private func show(_ text: String, style: SnackbarStyle) {
        dismissTask?.cancel()
        nextID += 1
        let message = SnackbarMessage(id: nextID, text: text, style: style)
        current = message
        let visibleFor = isVoiceOverRunning() ? accessibleDuration : duration
        dismissTask = Task { [weak self, clock] in
            try? await clock.sleep(for: visibleFor)
            guard !Task.isCancelled, self?.current?.id == message.id else { return }
            self?.current = nil
        }
    }
}
