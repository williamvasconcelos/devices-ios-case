import Domain
@testable import Presentation
import Testing

@MainActor
struct DeviceInfoViewModelTests {
    let snackbar = SnackbarCenter(duration: .seconds(60))

    @Test func videoRows() async throws {
        let viewModel = DeviceInfoViewModel(
            deviceID: "v1",
            repository: FakeRepository(devices: [Fixture.camera]),
            snackbar: snackbar
        )
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }
        #expect(viewModel.rows.map(\.label) == ["Tipo", "Número de série", "Usuário"])
        #expect(viewModel.rows.map(\.value) == ["Vídeo", "ABC123", "admin"])
    }

    @Test func alarmRowsShowAlarmTypeAndFormattedMAC() async throws {
        let viewModel = DeviceInfoViewModel(
            deviceID: "a1",
            repository: FakeRepository(devices: [Fixture.alarm]),
            snackbar: snackbar
        )
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }
        // The prototype says "Vídeo" here; that's a copy error, alarms show "Alarme".
        #expect(viewModel.rows.map(\.value) == ["Alarme", "A0:B1:C2:D3:E4:F5"])
        #expect(viewModel.rows.allSatisfy { !$0.value.contains("1234") }) // never shows the password
    }

    @Test func closesWhenTheDeviceDisappears() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        let viewModel = DeviceInfoViewModel(deviceID: "v1", repository: repository, snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }

        repository.emit([])
        try await waitUntil { viewModel.wasRemoved }
    }

    @Test func togglesFavoriteLocally() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        let viewModel = DeviceInfoViewModel(deviceID: "v1", repository: repository, snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }
        await viewModel.toggleFavorite()
        #expect(repository.calls == ["favorite v1 true"])
    }

    @Test func deleteReportsResult() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        let viewModel = DeviceInfoViewModel(deviceID: "v1", repository: repository, snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }

        await viewModel.delete()
        #expect(repository.calls == ["delete v1"])
        #expect(snackbar.current?.text == "Dispositivo removido")
    }
}
