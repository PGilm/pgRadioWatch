import XCTest
@testable import pgRadioWatch

final class pgRadioWatchTests: XCTestCase {
    func testDefaultArgumentsControlBothRadios() throws {
        var arguments = Arguments()
        try arguments.parse([])
        XCTAssertTrue(arguments.configuration.wifi)
        XCTAssertTrue(arguments.configuration.bluetooth)
        XCTAssertTrue(arguments.configuration.screensaver)
    }

    func testDisableOptionsAreParsed() throws {
        var arguments = Arguments()
        try arguments.parse(["--no-wifi", "--no-bluetooth", "--no-screensaver"])
        XCTAssertFalse(arguments.configuration.wifi)
        XCTAssertFalse(arguments.configuration.bluetooth)
        XCTAssertFalse(arguments.configuration.screensaver)
    }
}
