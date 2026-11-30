import XCTest

/// End-to-end flows on the real UI, against the in-memory sample server (`-ui-testing`): no network, no real API.
@MainActor
final class DevicesUITests: XCTestCase {
    private let app = XCUIApplication()

    private func launch(_ extra: String...) {
        continueAfterFailure = false
        app.launchArguments = ["-ui-testing"] + extra
        app.launch()
        XCTAssertTrue(app.navigationBars["Meus dispositivos"].waitForExistence(timeout: 10))
    }

    private func fill(_ label: String, with text: String, secure: Bool = false) {
        let field = secure ? app.secureTextFields[label] : app.textFields[label]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "missing field \(label)")
        field.tap()
        field.typeText(text)
    }

    func testListShowsSampleDevices() {
        launch()
        XCTAssertTrue(app.staticTexts["Câmera 1"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["3 dispositivos"].exists)
        XCTAssertTrue(app.staticTexts["Central de alarme"].exists)
        XCTAssertTrue(app.staticTexts["A0:B1:C2:D3:E4:F5"].exists)
    }

    func testSavingAnEmptyFormShowsRequiredFieldErrors() {
        launch()
        app.buttons["add-device"].tap()
        app.buttons["save"].tap()
        let required = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Campo obrigatório"))
        XCTAssertTrue(required.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(required.count, 4)
    }

    func testCreatingACameraAddsItToTheList() {
        launch()
        app.buttons["add-device"].tap()
        fill("Nome", with: "Camera Teste")
        fill("Número de série", with: "SN123")
        fill("Usuário", with: "admin")
        fill("Senha", with: "1234", secure: true)
        app.buttons["save"].tap()

        XCTAssertTrue(app.staticTexts["Camera Teste"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["4 dispositivos"].waitForExistence(timeout: 5))
    }

    func testFavoriteFromActionsSheetAppearsUnderFavoritesChip() {
        launch()
        app.buttons["more-v1"].tap()
        let favorite = app.buttons["action-Marcar favorito"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 5))
        favorite.tap()

        let chip = app.buttons["chip-favorites"]
        XCTAssertTrue(chip.waitForExistence(timeout: 5))
        chip.tap()
        XCTAssertTrue(app.staticTexts["Câmera 1"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Câmera 2"].exists)
    }

    func testDeletingAsksForConfirmationAndRemovesTheDevice() {
        launch()
        app.buttons["more-v2"].tap()
        let remove = app.buttons["action-Remover dispositivo"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()

        let alert = app.alerts["Remover dispositivo?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Remover"].tap()

        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.staticTexts["Câmera 2"])
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.staticTexts["2 dispositivos"].exists)
    }

    /// Information screen: the coordinator opens the edit form over the pushed screen, and a confirmed removal
    /// leaves the screen and returns to the list.
    func testInformationScreenOpensEditAndRemovalReturnsToTheList() {
        launch()
        app.staticTexts["Câmera 1"].tap()
        XCTAssertTrue(app.navigationBars["Informações"].waitForExistence(timeout: 5))

        app.navigationBars["Informações"].buttons["Editar"].tap()
        XCTAssertTrue(app.navigationBars["Editar dispositivo"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["Nome"].value as? String, "Câmera 1")
        app.buttons["Cancelar"].tap()

        let remove = app.buttons["Remover dispositivo"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        let alert = app.alerts["Remover dispositivo?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["Remover"].tap()

        XCTAssertTrue(app.navigationBars["Meus dispositivos"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2 dispositivos"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Câmera 1"].exists)
    }

    func testOfflineCreateIsQueuedAndExplained() {
        launch("-ui-testing-offline")
        let banner = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Sem conexão. Você pode")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 5))

        app.buttons["add-device"].tap()
        fill("Nome", with: "Offline")
        fill("Número de série", with: "SN1")
        fill("Usuário", with: "admin")
        fill("Senha", with: "1234", secure: true)
        app.buttons["save"].tap()

        XCTAssertTrue(app.staticTexts["Offline"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Sem conexão. 1 alteração aguardando envio."].waitForExistence(timeout: 5))
    }
}
