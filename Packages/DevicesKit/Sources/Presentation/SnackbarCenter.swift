import Foundation

public struct SnackbarMessage: Equatable, Identifiable, Sendable {
    public enum Style: Sendable { case success, error }
    public let id = UUID()
    public let text: String
    public let style: Style
}

/// Shared queue for operation feedback. Shows one message at a time; a new message replaces the current one.
@MainActor
public final class SnackbarCenter: ObservableObject {
    @Published public private(set) var current: SnackbarMessage?
    private let duration: Duration
    private var dismissTask: Task<Void, Never>?

    public init(duration: Duration = .seconds(3)) {
        self.duration = duration
    }

    public func success(_ text: String) {
        show(SnackbarMessage(text: text, style: .success))
    }

    public func error(_ text: String) {
        show(SnackbarMessage(text: text, style: .error))
    }

    public func dismiss() {
        dismissTask?.cancel()
        current = nil
    }

    private func show(_ message: SnackbarMessage) {
        dismissTask?.cancel()
        current = message
        dismissTask = Task { [weak self, duration] in
            try? await Task.sleep(for: duration)
            guard !Task.isCancelled, self?.current?.id == message.id else { return }
            self?.current = nil
        }
    }
}
