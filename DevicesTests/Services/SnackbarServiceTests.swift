@testable import Devices
import Testing

/// The real snackbar service with a `ClockMock`: the auto-dismiss "waits" without real time passing.
@MainActor
struct SnackbarServiceTests {
    let clock = ClockMock()

    @Test func test_success_showsMessageThenDismissesAfterTheDuration() async {
        let sut = SnackbarService(duration: .seconds(3), clock: clock, isVoiceOverRunning: { false })

        sut.success("Ok")
        #expect(sut.current?.text == "Ok")
        #expect(sut.current?.style == .success)

        await sut.dismissTask?.value
        #expect(sut.current == nil)
        #expect(clock.sleeps == [.seconds(3)])
    }

    @Test func test_withVoiceOver_messagesStayLonger() async {
        let sut = SnackbarService(
            duration: .seconds(3), accessibleDuration: .seconds(10), clock: clock, isVoiceOverRunning: { true }
        )

        sut.error("Não foi possível salvar")
        await sut.dismissTask?.value

        #expect(clock.sleeps == [.seconds(10)])
    }

    @Test func test_newMessage_replacesTheCurrentOneAndCancelsItsTimer() {
        let sut = SnackbarService(clock: clock, isVoiceOverRunning: { false })

        sut.success("Primeira")
        let firstTimer = sut.dismissTask
        sut.error("Segunda")

        #expect(firstTimer?.isCancelled == true) // the first timer can't dismiss the second message
        #expect(sut.current?.text == "Segunda")
        #expect(sut.current?.style == .error)
    }

    @Test func test_dismiss_hidesTheMessageImmediately() {
        let sut = SnackbarService(clock: clock, isVoiceOverRunning: { false })
        sut.success("Ok")

        sut.dismiss()

        #expect(sut.current == nil)
    }
}
