/// Holds a mock call until the test opens it, so a test can look at the state while work is still in flight,
/// without sleeping, polling or timeouts.
actor TestGate {
    private var isOpen = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var watchers: [CheckedContinuation<Void, Never>] = []

    /// Called by the mock: suspends until the gate opens.
    func wait() async {
        guard !isOpen else { return }
        watchers.forEach { $0.resume() }
        watchers.removeAll()
        await withCheckedContinuation { waiting.append($0) }
    }

    /// Called by the test: returns once a call is held at the gate.
    func someoneIsWaiting() async {
        guard waiting.isEmpty else { return }
        await withCheckedContinuation { watchers.append($0) }
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting.removeAll()
    }
}
