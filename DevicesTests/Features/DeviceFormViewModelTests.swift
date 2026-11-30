@testable import Devices
import Testing

@MainActor
struct DeviceFormViewModelTests {
    let repository = DeviceRepositoryMock()
    let snackbar = SnackbarServiceMock()

    private func makeSUT(_ mode: DeviceFormViewModel.Mode = .create) -> DeviceFormViewModel {
        withDependencies(.mock(repository: repository, snackbar: snackbar)) {
            DeviceFormViewModel(mode: mode)
        }
    }

    private func fillValidCamera(_ sut: DeviceFormViewModel) {
        sut.name = "Garagem"
        sut.serial = "ABC"
        sut.username = "admin"
        sut.password = "x"
    }

    @Test func test_init_create_startsEmptyAndLetsUserChooseKind() {
        let sut = makeSUT()

        #expect(sut.title == "Novo dispositivo")
        #expect(sut.canChangeKind)
        #expect(sut.fields == [.name, .serial, .username, .password])

        sut.kind = .alarm
        #expect(sut.fields == [.name, .macAddress, .password])
    }

    @Test func test_init_edit_prefillsDataWithFormattedMACAndLocksKind() {
        let sut = makeSUT(.edit(Fixture.alarm))

        #expect(sut.title == "Editar dispositivo")
        #expect(!sut.canChangeKind)
        #expect(sut.name == "Central Casa")
        #expect(sut.macAddress == "A0:B1:C2:D3:E4:F5")
        #expect(sut.password == "123456")
    }

    @Test func test_save_withEmptyFields_showsFieldErrorsAndNeverCallsRepository() async {
        let sut = makeSUT()

        let saved = await sut.save()

        #expect(!saved)
        #expect(sut.errors == [
            .name: "Campo obrigatório", .serial: "Campo obrigatório", .username: "Campo obrigatório",
            .password: "Campo obrigatório"
        ])
        #expect(repository.calls.isEmpty)
    }

    @Test func test_errors_appearOnlyAfterFirstSave_thenUpdateWhileTyping() async {
        let sut = makeSUT()
        sut.name = ""
        #expect(sut.errors.isEmpty)

        _ = await sut.save()
        sut.name = "Garagem"

        #expect(sut.errors[.name] == nil)
        #expect(sut.errors[.serial] == "Campo obrigatório")
    }

    @Test func test_save_withInvalidAlarmData_explainsTheRules() async {
        let sut = makeSUT()
        sut.kind = .alarm
        sut.name = "Casa"
        sut.macAddress = "A0B1"
        sut.password = "12345"

        _ = await sut.save()

        #expect(sut.errors[.macAddress] == "Use 12 caracteres hexadecimais (ex.: A0:B1:C2:D3:E4:F5)")
        #expect(sut.errors[.password] == "A senha deve ter 4 ou 6 dígitos numéricos")
    }

    @Test func test_save_validCreate_savesAndReportsSuccess() async {
        let sut = makeSUT()
        fillValidCamera(sut)

        let saved = await sut.save()

        #expect(saved)
        #expect(repository.calls == [.create(name: "Garagem")])
        #expect(snackbar.messages == [.success("Dispositivo adicionado")])
        #expect(!sut.isSaving)
    }

    @Test func test_save_edit_sendsUpdate() async {
        let sut = makeSUT(.edit(Fixture.camera))
        sut.name = "Portão"

        let saved = await sut.save()

        #expect(saved)
        #expect(repository.calls == [.update(id: "v1", name: "Portão")])
        #expect(snackbar.messages == [.success("Dispositivo atualizado")])
    }

    @Test func test_save_withDuplicateSerial_pointsAtTheField() async {
        repository.updateResult = .failure(.conflict)
        let sut = makeSUT(.edit(Fixture.camera))

        let saved = await sut.save()

        #expect(!saved)
        #expect(sut.errors[.serial] == "Já existe uma câmera com este número de série")
        #expect(snackbar.messages == [.error("Não foi possível salvar. Já existe um dispositivo com esse identificador.")])
    }

    @Test func test_save_withTimeout_keepsFormOpenWithMessage() async {
        repository.updateResult = .failure(.timeout)
        let sut = makeSUT(.edit(Fixture.alarm))

        let saved = await sut.save()

        #expect(!saved)
        #expect(snackbar.messages == [.error("Não foi possível salvar. O servidor demorou para responder. Tente novamente.")])
    }
}
