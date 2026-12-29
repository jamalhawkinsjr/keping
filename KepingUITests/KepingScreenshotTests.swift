import XCTest

final class KepingScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureAppScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestSeedDemoData"]
        app.launch()

        sleep(2)
        saveScreenshot(named: "01-dashboard")

        app.tabBars.buttons["Transaksi"].tap()
        sleep(1)
        saveScreenshot(named: "02-transaksi")

        app.tabBars.buttons["Analitik"].tap()
        sleep(1)
        saveScreenshot(named: "03-analitik")

        app.tabBars.buttons["Pengaturan"].tap()
        sleep(1)
        saveScreenshot(named: "04-pengaturan")

        app.tabBars.buttons["Dashboard"].tap()
        sleep(1)
        let fab = app.buttons["Tambah Transaksi"]
        if fab.waitForExistence(timeout: 3) {
            fab.tap()
            let splitButton = app.buttons["Split Bill / Talangan"]
            if splitButton.waitForExistence(timeout: 3) {
                splitButton.tap()
                sleep(1)
                saveScreenshot(named: "05-tambah-transaksi")
            }
        }
    }

    @MainActor
    private func saveScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name).png"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
