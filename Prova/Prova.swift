import XCTest

/// Usa o Otto como uma pessoa, na tela e na ilha, e fotografa cada passo.
@MainActor final class Prova: XCTestCase {
    private let app = XCUIApplication()
    private let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private func photo(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        (shot.name, shot.lifetime) = (name, .keepAlways)
        add(shot)
    }

    private func ask(_ text: String, _ more: [String] = []) {
        app.terminate()
        app.launchArguments = ["-pede", text] + more
        app.launch()
    }

    private func openIsland() {
        home.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0)).withOffset(.init(dx: 0, dy: 32)).press(forDuration: 1.2)
        sleep(1)
    }

    private func leave() {
        for _ in 0 ..< 3 where app.state == .runningForeground {
            XCUIDevice.shared.press(.home)
            sleep(2)
        }
    }

    /// Com a IA de mentira de teste/ia.py: a primeira nunca responde, a segunda responde, e "sossego" cala todas.
    func testAnswer() {
        continueAfterFailure = true
        let fake = ["-ia", "http://localhost:8123"]
        ask("por que o céu é azul", fake)
        XCTAssertTrue(app.buttons["Parar"].waitForExistence(timeout: 12), "Não avisou que está demorando")
        photo("j-demorando")
        XCTAssertTrue(app.staticTexts["Por causa da luz do sol."].waitForExistence(timeout: 20), "A segunda IA não assumiu")
        photo("k-respondeu")
        ask("por que eu gosto de sossego", fake)
        let gave = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'demor' AND label CONTAINS 'Tente de novo'")).firstMatch
        XCTAssertTrue(gave.waitForExistence(timeout: 58), "Ficou pensando para sempre")
        photo("l-desistiu")
    }

    /// O É golpe? dentro do app e na folha de compartilhar, com o site de verdade.
    func testScam() {
        continueAfterFailure = true
        let message = "Parabéns! Você ganhou um iPhone 17. Clique em http://premio-apple.top/resgate e pague a taxa de R$ 19,90 por Pix"
        ask("é golpe? " + message)
        XCTAssertTrue(app.staticTexts["É golpe."].waitForExistence(timeout: 40), "O app não deu o veredito")
        sleep(1)
        photo("m-golpe")
        app.terminate()
        app.launchArguments = ["-compartilha", message]
        app.launch()
        sleep(4)
        photo("n-compartilhar")
        // O iPhone mostra ali o nome do app, e não o da extensão.
        let mine = app.cells.matching(NSPredicate(format: "label == 'É golpe?' OR label == 'Otto'")).firstMatch
        XCTAssertTrue(mine.waitForExistence(timeout: 8), "O É golpe? não apareceu na folha")
        print("FOLHA", app.cells.allElementsBoundByIndex.map(\.label))
        if mine.exists { mine.tap() }
        XCTAssertTrue(app.staticTexts["É golpe."].waitForExistence(timeout: 40), "A folha não deu o veredito")
        photo("o-folha-golpe")
    }

    func testIsland() {
        continueAfterFailure = true
        ask("vira um gato|fica rosa")
        sleep(4)
        leave()
        sleep(2)
        photo("a-ilha")
        openIsland()
        photo("a1-ilha-aberta")
        XCTAssertNotEqual(app.state, .runningForeground, "Segurar a ilha abriu o app")

        ask("timer de 1 minuto para o chá")
        let allow = home.buttons["Allow"]
        XCTAssertTrue(allow.waitForExistence(timeout: 8), "Não pediu para usar o alarme")
        photo("b0-permissao")
        for _ in 0 ..< 3 where allow.exists {
            allow.tap()
            sleep(2)
        }
        photo("b-app-timer")
        XCUIDevice.shared.press(.home)
        sleep(2)
        openIsland()
        sleep(1)
        photo("c-timer-aberto")
        let pause = home.buttons["Pausar"]
        XCTAssertTrue(pause.waitForExistence(timeout: 3), "Pausar não apareceu")
        if pause.exists { pause.tap() }
        let go = home.buttons["Continuar"]
        XCTAssertTrue(go.waitForExistence(timeout: 6), "Pausar não pausou")
        photo("d-pausado")
        if go.exists { go.tap() }
        XCTAssertTrue(pause.waitForExistence(timeout: 6), "Continuar não continuou")
        home.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.72)).tap() // fora dela, a ilha fecha
        sleep(2)
        photo("d1-fechada")
        sleep(52)
        photo("e-tocou")
        sleep(12)
        photo("e1-depois")
        let again = home.buttons["Em 10 min"]
        if !again.waitForExistence(timeout: 15) { openIsland() }
        photo("f-acabou")
        XCTAssertTrue(again.waitForExistence(timeout: 5), "O alarme não mostrou os botões")
        if again.exists { again.tap() }
        sleep(4)
        photo("g-de-novo")
        openIsland()
        sleep(1)
        photo("g1-de-novo-aberta")

        app.terminate()
        app.launchArguments = []
        app.launch()
        app.buttons["Falar"].tap()
        for name in ["Allow", "OK", "Allow"] where home.buttons[name].waitForExistence(timeout: 4) { home.buttons[name].tap() }
        sleep(2)
        photo("h-ouvindo")
        sleep(8)
        photo("i-depois-de-ouvir")
        XCTAssertEqual(app.state, .runningForeground, "O app caiu ao ouvir")
    }
}
