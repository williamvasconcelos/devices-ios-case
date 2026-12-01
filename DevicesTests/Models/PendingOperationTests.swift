@testable import Devices
import Foundation
import Testing

struct PendingOperationTests {
    private let draftA = DeviceDraft(name: "A", details: .video(VideoInfo(serial: "S", username: "u", password: "p")))
    private let draftB = DeviceDraft(name: "B", details: .video(VideoInfo(serial: "S", username: "u", password: "p")))
    private let date = Date(timeIntervalSince1970: 100)

    private func operation(_ action: PendingOperationAction, revision: Int = 0) -> PendingOperation {
        PendingOperation(deviceID: "d1", action: action, createdAt: date, revision: revision)
    }

    @Test func test_firstChangeIsQueuedAsIs() {
        let new = operation(.update(draftA))
        #expect(PendingOperation.merge(nil, with: new) == new)
    }

    @Test func test_createThenEditIsOneCreateWithLatestData() {
        let merged = PendingOperation.merge(operation(.create(draftA)), with: operation(.update(draftB)))
        #expect(merged?.action == .create(draftB))
        #expect(merged?.revision == 1)
    }

    @Test func test_createThenDeleteCancelsOut() {
        #expect(PendingOperation.merge(operation(.create(draftA)), with: operation(.delete(.video))) == nil)
    }

    @Test func test_editThenEditKeepsTheLastOne() {
        let merged = PendingOperation.merge(operation(.update(draftA)), with: operation(.update(draftB)))
        #expect(merged?.action == .update(draftB))
    }

    @Test func test_editThenDeleteIsDelete() {
        let merged = PendingOperation.merge(operation(.update(draftA)), with: operation(.delete(.video)))
        #expect(merged?.action == .delete(.video))
    }

    @Test func test_mergeKeepsTheOriginalQueuePosition() {
        let later = PendingOperation(deviceID: "d1", action: .update(draftB), createdAt: date.addingTimeInterval(60))
        #expect(PendingOperation.merge(operation(.update(draftA)), with: later)?.createdAt == date)
    }

    @Test func test_newDataStartsWithNoFailedAttemptsButKeepsTheTimeoutNote() {
        let failing = PendingOperation(
            deviceID: "d1", action: .create(draftA), createdAt: date, failedAttempts: 3, mayHaveBeenApplied: true
        )

        let merged = PendingOperation.merge(failing, with: operation(.update(draftB)))

        #expect(merged?.failedAttempts == 0)
        #expect(merged?.mayHaveBeenApplied == true) // the earlier attempt may still be on the server
    }

    @Test(arguments: [DeviceError.offline, .timeout, .server(statusCode: 503), .unauthorized, .cancelled])
    func test_transientErrorsKeepTheOperation(error: DeviceError) {
        #expect(error.isTransient)
    }

    @Test(arguments: [DeviceError.server(statusCode: 500), .invalidResponse, .unknown])
    func test_serverFailuresCountTowardTheRetryLimit(error: DeviceError) {
        #expect(error.countsTowardRetryLimit)
    }

    @Test(arguments: [DeviceError.offline, .timeout, .unauthorized, .missingConfiguration, .storage, .cancelled])
    func test_connectionAndSetupErrorsNeverCountTowardTheRetryLimit(error: DeviceError) {
        #expect(!error.countsTowardRetryLimit)
    }

    @Test(arguments: [DeviceError.conflict, .invalidData(["x"]), .notFound])
    func test_rejectionsDiscardTheOperation(error: DeviceError) {
        #expect(!error.isTransient)
    }
}
