@testable import Devices
import Testing

@MainActor
struct DeviceInfoViewModelTests {
    let repository = DeviceRepositoryMock()
    let snackbar = SnackbarServiceMock()

    private func makeSUT(deviceID: String) -> DeviceInfoViewModel {
        withDependencies(.mock(repository: repository, snackbar: snackbar)) {
            DeviceInfoViewModel(deviceID: deviceID)
        }
    }

    @Test func test_start_withCamera_showsTypeSerialAndUser() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT(deviceID: "v1")

        await sut.start()

        #expect(sut.rows.map(\.label) == ["Tipo", "Número de série", "Usuário"])
        #expect(sut.rows.map(\.value) == ["Vídeo", "ABCDE12345678", "admin"])
    }

    @Test func test_start_withAlarm_showsAlarmTypeAndFormattedMACButNeverThePassword() async {
        repository.emissions = [[Fixture.alarm]]
        let sut = makeSUT(deviceID: "a1")

        await sut.start()

        // The prototype says "Vídeo" here; that's a copy error, alarms show "Alarme".
        #expect(sut.rows.map(\.value) == ["Alarme", "A0:B1:C2:D3:E4:F5"])
        #expect(sut.rows.allSatisfy { !$0.value.contains("123456") })
    }

    @Test func test_start_whenDeviceDisappears_asksTheScreenToClose() async {
        repository.emissions = [[Fixture.camera], []]
        let sut = makeSUT(deviceID: "v1")

        await sut.start()

        #expect(sut.wasRemoved)
    }

    @Test func test_toggleFavorite_marksItLocally() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT(deviceID: "v1")
        await sut.start()

        await sut.toggleFavorite()

        #expect(repository.calls == [.setFavorite(id: "v1", isFavorite: true)])
    }

    @Test func test_toggleFavorite_whenStorageFails_reportsIt() async {
        repository.emissions = [[Fixture.camera]]
        repository.favoriteError = .storage
        let sut = makeSUT(deviceID: "v1")
        await sut.start()

        await sut.toggleFavorite()

        #expect(snackbar.messages == [.error("Não foi possível acessar os dados salvos no aparelho.")])
    }

    @Test func test_delete_reportsResult() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT(deviceID: "v1")
        await sut.start()

        await sut.delete()

        #expect(repository.calls == [.delete(id: "v1")])
        #expect(snackbar.messages == [.success("Dispositivo removido")])
    }

    @Test func test_didCopy_confirmsWhatWasCopied() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT(deviceID: "v1")
        await sut.start()

        sut.didCopy(sut.rows[1])

        #expect(snackbar.messages == [.success("Número de série copiado")])
    }
}
