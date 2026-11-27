@testable import Presentation
import Testing

@MainActor
struct SnackbarCenterTests {
    @Test func dismissesAutomatically() async throws {
        let center = SnackbarCenter(duration: .milliseconds(50))
        center.success("Ok")
        #expect(center.current?.text == "Ok")
        try await waitUntil { center.current == nil }
    }

    @Test func newMessageReplacesTheCurrentOneAndRestartsTheTimer() async throws {
        let center = SnackbarCenter(duration: .milliseconds(200))
        center.success("Primeira")
        try await Task.sleep(for: .milliseconds(150))
        center.error("Segunda")
        try await Task.sleep(for: .milliseconds(100))
        #expect(center.current?.text == "Segunda") // the first timer must not dismiss the second message
        #expect(center.current?.style == .error)
    }
}
