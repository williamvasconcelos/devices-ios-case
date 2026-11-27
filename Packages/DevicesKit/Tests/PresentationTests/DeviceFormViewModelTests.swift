import Domain
@testable import Presentation
import Testing

@MainActor
struct DeviceFormViewModelTests {
    let repository = FakeRepository()
    let snackbar = SnackbarCenter(duration: .seconds(60))

    private func form(_ mode: DeviceFormViewModel.Mode = .create) -> DeviceFormViewModel {
        DeviceFormViewModel(mode: mode, repository: repository, snackbar: snackbar)
    }

    @Test func createStartsEmptyAndAllowsChoosingKind() {
        let viewModel = form()
        #expect(viewModel.title == "Novo dispositivo")
        #expect(viewModel.canChangeKind)
        #expect(viewModel.fields == [.name, .serial, .username, .password])
        viewModel.kind = .alarm
        #expect(viewModel.fields == [.name, .macAddress, .password])
    }

    @Test func editPrefillsDataWithFormattedMACAndLocksKind() {
        let viewModel = form(.edit(Fixture.alarm))
        #expect(viewModel.title == "Editar dispositivo")
        #expect(!viewModel.canChangeKind)
        #expect(viewModel.name == "Central Casa")
        #expect(viewModel.macAddress == "A0:B1:C2:D3:E4:F5")
        #expect(viewModel.password == "1234")
    }

    @Test func invalidSaveShowsFieldErrorsAndNeverCallsTheServer() async {
        let viewModel = form()
        let saved = await viewModel.save()
        #expect(!saved)
        #expect(viewModel.errors == [
            .name: "Campo obrigatório", .serial: "Campo obrigatório", .username: "Campo obrigatório",
            .password: "Campo obrigatório"
        ])
        #expect(repository.calls.isEmpty)
    }

    @Test func errorsAppearOnlyAfterFirstSaveThenUpdateLive() async {
        let viewModel = form()
        viewModel.name = ""
        #expect(viewModel.errors.isEmpty)

        _ = await viewModel.save()
        viewModel.name = "Garagem"
        #expect(viewModel.errors[.name] == nil)
        #expect(viewModel.errors[.serial] == "Campo obrigatório")
    }

    @Test func alarmRulesAreExplained() async {
        let viewModel = form()
        viewModel.kind = .alarm
        viewModel.name = "Casa"
        viewModel.macAddress = "A0B1"
        viewModel.password = "12345"
        _ = await viewModel.save()
        #expect(viewModel.errors[.macAddress] == "Use 12 caracteres hexadecimais (ex.: A0:B1:C2:D3:E4:F5)")
        #expect(viewModel.errors[.password] == "A senha deve ter 4 ou 6 dígitos numéricos")
    }

    @Test func validCreateSavesAndReportsSuccess() async {
        let viewModel = form()
        viewModel.name = "Garagem"
        viewModel.serial = "ABC"
        viewModel.username = "admin"
        viewModel.password = "x"

        #expect(await viewModel.save())
        #expect(repository.calls == ["create Garagem"])
        #expect(snackbar.current?.text == "Dispositivo adicionado")
        #expect(!viewModel.isSaving)
    }

    @Test func editSavesUpdate() async {
        let viewModel = form(.edit(Fixture.camera))
        viewModel.name = "Portão"
        #expect(await viewModel.save())
        #expect(repository.calls == ["update v1 Portão"])
        #expect(snackbar.current?.text == "Dispositivo atualizado")
    }

    @Test func duplicateSerialPointsAtTheField() async {
        repository.writeError = .conflict
        let viewModel = form(.edit(Fixture.camera))
        #expect(await viewModel.save() == false)
        #expect(viewModel.errors[.serial] == "Já existe uma câmera com este número de série")
        #expect(snackbar.current?.style == .error)
    }

    @Test func networkFailureKeepsTheFormOpenWithMessage() async {
        repository.writeError = .timeout
        let viewModel = form(.edit(Fixture.alarm))
        #expect(await viewModel.save() == false)
        #expect(snackbar.current?.text == "Não foi possível salvar. O servidor demorou para responder. Tente novamente.")
    }
}
