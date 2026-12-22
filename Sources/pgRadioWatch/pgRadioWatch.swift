// pgRadioWatch
// (C) PG Service 2026
//
// Licensed under the MIT License; see LICENSE in the project repository.

import AppKit
import Foundation

// Runtime options selected from command-line arguments.
struct Configuration: Sendable {
    var wifi = true
    var bluetooth = true
    var screensaver = true
    var wifiDevice = "en0"

    static func usage() -> String {
        """
        Usage: pgRadioWatch [options]

        Monitors macOS sleep/display/screen-saver events and changes radios.

        Options:
          --no-wifi          Do not control Wi-Fi
          --no-bluetooth     Do not control Bluetooth
          --no-screensaver   Ignore screen-saver start/stop events
          --wifi-device NAME Use this Wi-Fi network interface (default: en0)
          --on               Turn enabled radios on and exit
          --off              Turn enabled radios off and exit
          --status           Show enabled radios/tools and exit
          -h, --help         Show this help
        """
    }
}

enum CommandError: Error, CustomStringConvertible {
    case unknownOption(String)
    case missingValue(String)
    case conflictingActions

    var description: String {
        switch self {
        case .unknownOption(let option): "Unknown option: \(option)"
        case .missingValue(let option): "Missing value for \(option)"
        case .conflictingActions: "--on and --off cannot be used together"
        }
    }
}

enum Action {
    // Action determines whether the program watches events or performs one operation.
    case run
    case on
    case off
    case status
}

struct Arguments {
    var configuration = Configuration()
    var action: Action = .run

    mutating func parse(_ arguments: [String]) throws {
        // Scan arguments one at a time so options and option values stay paired.
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            switch argument {
            case "--no-wifi": configuration.wifi = false
            case "--no-bluetooth": configuration.bluetooth = false
            case "--no-screensaver": configuration.screensaver = false
            case "--wifi-device":
                index += 1
                guard index < arguments.count else { throw CommandError.missingValue(argument) }
                configuration.wifiDevice = arguments[index]
            case "--on":
                guard action == .run || action == .on else { throw CommandError.conflictingActions }
                action = .on
            case "--off":
                guard action == .run || action == .off else { throw CommandError.conflictingActions }
                action = .off
            case "--status": action = .status
            case "-h", "--help":
                print(Configuration.usage())
                exit(0)
            default: throw CommandError.unknownOption(argument)
            }
            index += 1
        }
    }
}

final class RadioController: @unchecked Sendable {
    let configuration: Configuration

    init(configuration: Configuration) { self.configuration = configuration }

    func blueutilPath() -> String? {
        // Search common Apple Silicon, Intel, and system locations for blueutil.
        let candidates = ["/opt/homebrew/bin/blueutil", "/usr/local/bin/blueutil", "/usr/bin/blueutil"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    @discardableResult
    func run(_ executable: String, _ arguments: [String]) -> Bool {
        // Process.run synchronizes the external command with this invocation.
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            print("Failed to run \(executable): \(error.localizedDescription)")
            return false
        }
    }

    func set(on: Bool) {
        // Apply only the radios enabled in Configuration.
        if configuration.wifi {
            let ok = run("/usr/sbin/networksetup", ["-setairportpower", configuration.wifiDevice, on ? "on" : "off"])
            print("Wi-Fi \(on ? "on" : "off"): \(ok ? "ok" : "failed")")
        }
        if configuration.bluetooth {
            if let blueutil = blueutilPath() {
                let ok = run(blueutil, ["--power", on ? "1" : "0"])
                print("Bluetooth \(on ? "on" : "off"): \(ok ? "ok" : "failed")")
            } else {
                print("Bluetooth control requested, but blueutil was not found.")
                print("Install it with: brew install blueutil")
            }
        }
    }

    func printStatus() {
        // Report effective settings and tool availability without changing radios.
        print("Wi-Fi control: \(configuration.wifi ? "enabled" : "disabled")")
        print("Wi-Fi device: \(configuration.wifiDevice)")
        print("Bluetooth control: \(configuration.bluetooth ? "enabled" : "disabled")")
        print("blueutil: \(blueutilPath() ?? "not found")")
    }
}

final class RadioWatch {
    let controller: RadioController
    let configuration: Configuration

    init(configuration: Configuration) {
        self.configuration = configuration
        self.controller = RadioController(configuration: configuration)
    }

    func start() {
        // macOS posts these notifications on its main run loop.
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [controller] _ in controller.set(on: false) }
        workspaceCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [controller] _ in controller.set(on: true) }
        workspaceCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [controller] _ in controller.set(on: false) }
        workspaceCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [controller] _ in controller.set(on: true) }

        if configuration.screensaver {
            // Screen saver events use DistributedNotificationCenter rather than NSWorkspace.
            let center = DistributedNotificationCenter.default()
            center.addObserver(forName: Notification.Name("com.apple.screensaver.didstart"), object: nil, queue: .main) { [controller] _ in controller.set(on: false) }
            center.addObserver(forName: Notification.Name("com.apple.screensaver.didstop"), object: nil, queue: .main) { [controller] _ in controller.set(on: true) }
        }

        print("pgRadioWatch is monitoring; press Control-C to stop.")
        controller.printStatus()
        // Keeping the main run loop alive receives notifications until interrupted.
        RunLoop.main.run()
    }
}

@main
struct pgRadioWatch {
    static func main() {
        // Parse once so every one-shot and monitor mode uses the same configuration.
        var arguments = Arguments()
        do { try arguments.parse(Array(CommandLine.arguments.dropFirst())) }
        catch {
            print(error)
            print(Configuration.usage())
            exit(64)
        }

        let controller = RadioController(configuration: arguments.configuration)
        // Dispatch to the requested one-shot operation or start long-running monitoring.
        switch arguments.action {
        case .on: controller.set(on: true)
        case .off: controller.set(on: false)
        case .status: controller.printStatus()
        case .run: RadioWatch(configuration: arguments.configuration).start()
        }
    }
}
