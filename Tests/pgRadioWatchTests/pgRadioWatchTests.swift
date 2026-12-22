import XCTest
@testable import pgRadioWatch

final class pgRadioWatchTests: XCTestCase {
    func testDefaultArgumentsControlBothRadios() throws {
        var arguments = Arguments()
        try arguments.parse([])
        XCTAssertTrue(arguments.configuration.wifi)
        XCTAssertTrue(arguments.configuration.bluetooth)
        XCTAssertTrue(arguments.configuration.wifiOff)
        XCTAssertTrue(arguments.configuration.wifiOn)
        XCTAssertTrue(arguments.configuration.systemWake)
        XCTAssertTrue(arguments.configuration.screensaverStop)
    }

    func testDisableOptionsAreParsed() throws {
        var arguments = Arguments()
        try arguments.parse([
            "--no-wifi", "--no-bluetooth", "--no-wifi-off", "--no-wifi-on",
            "--no-system-wake", "--no-screensaver-stop"
        ])
        XCTAssertFalse(arguments.configuration.wifi)
        XCTAssertFalse(arguments.configuration.bluetooth)
        XCTAssertFalse(arguments.configuration.wifiOff)
        XCTAssertFalse(arguments.configuration.wifiOn)
        XCTAssertFalse(arguments.configuration.systemWake)
        XCTAssertFalse(arguments.configuration.screensaverStop)
    }
}
