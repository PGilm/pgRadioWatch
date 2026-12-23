// pgRadioWatch
// Original Content (C) PG Service 2026 certain other content: Copilot (edited by PG Service)
//
// Licensed under the MIT License; see LICENSE in the project repository.
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, subject to the MIT License terms.

import AppKit
import Foundation

// Runtime options selected from command-line arguments.
struct Configuration: Codable, Sendable {
    var wifi = true
    var bluetooth = true
    var wifiDevice = "en0"
    var wifiOff = true
    var wifiOn = true
    var bluetoothOff = true
    var bluetoothOn = true
    var systemSleep = true
    var systemWake = true
    var displaySleep = true
    var displayWake = true
    var screensaverStart = true
    var screensaverStop = true

    private static var settingsURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("pgRadioWatch", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    static func loadSaved() -> Configuration {
        guard let settingsURL,
              let data = try? Data(contentsOf: settingsURL),
              let configuration = try? JSONDecoder().decode(Configuration.self, from: data)
        else {
            return Configuration()
        }
        return configuration
    }

    func save() {
        guard let settingsURL = Self.settingsURL else { return }
        do {
            try FileManager.default.createDirectory(
                at: settingsURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(self)
            try data.write(to: settingsURL, options: .atomic)
        } catch {
            print("Could not save settings: \(error.localizedDescription)")
        }
    }

    static func usage() -> String {
        """
        Usage: pgRadioWatch [options]

        Monitors macOS sleep/display/screen-saver events and changes radios.

        Options:
          --no-wifi          Do not control Wi-Fi
          --no-bluetooth     Do not control Bluetooth
          --no-wifi-off      Do not turn Wi-Fi off automatically
          --no-wifi-on       Do not turn Wi-Fi on automatically
          --no-bluetooth-off Do not turn Bluetooth off automatically
          --no-bluetooth-on  Do not turn Bluetooth on automatically
          --no-system-sleep  Ignore system sleep
          --no-system-wake   Ignore system wake
          --no-display-sleep Ignore display sleep
          --no-display-wake  Ignore display wake
          --no-screensaver-start Ignore screen-saver start
          --no-screensaver-stop  Ignore screen-saver stop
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
    var configuration: Configuration
    var action: Action = .run

    init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    mutating func parse(_ arguments: [String]) throws {
        // Scan arguments one at a time so options and option values stay paired.
        var index = 0
        while index < arguments.count {
            let argument = arguments[index]
            switch argument {
            case "--no-wifi":
                configuration.wifi = false
            case "--no-bluetooth":
                configuration.bluetooth = false
            case "--no-wifi-off":
                configuration.wifiOff = false
            case "--no-wifi-on":
                configuration.wifiOn = false
            case "--no-bluetooth-off":
                configuration.bluetoothOff = false
            case "--no-bluetooth-on":
                configuration.bluetoothOn = false
            case "--no-system-sleep":
                configuration.systemSleep = false
            case "--no-system-wake":
                configuration.systemWake = false
            case "--no-display-sleep":
                configuration.displaySleep = false
            case "--no-display-wake":
                configuration.displayWake = false
            case "--no-screensaver-start":
                configuration.screensaverStart = false
            case "--no-screensaver-stop":
                configuration.screensaverStop = false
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
            case "--status":
                action = .status
            case "-h", "--help":
                print(Configuration.usage())
                exit(0)
            default:
                throw CommandError.unknownOption(argument)
            }
            index += 1
        }
    }
}

final class RadioController: @unchecked Sendable {
    var configuration: Configuration

    init(configuration: Configuration) {
        self.configuration = configuration
    }

    func blueutilPath() -> String? {
        // Search common Apple Silicon, Intel, and system locations for blueutil.
        let candidates = [
            "/opt/homebrew/bin/blueutil",
            "/usr/local/bin/blueutil",
            "/usr/bin/blueutil"
        ]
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
        // Explicit --on/--off actions ignore automatic directional settings.
        set(on: on, automatic: false)
    }

    func set(on: Bool, automatic: Bool) {
        // Apply only the radios and directions enabled in Configuration.
        if configuration.wifi && (!automatic || (on ? configuration.wifiOn : configuration.wifiOff)) {
            let ok = run("/usr/sbin/networksetup",
                         ["-setairportpower", configuration.wifiDevice, on ? "on" : "off"])
            print("Wi-Fi \(on ? "on" : "off"): \(ok ? "ok" : "failed")")
        }
        if configuration.bluetooth && (!automatic || (on ? configuration.bluetoothOn : configuration.bluetoothOff)) {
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
        print("Wi-Fi automatic: off=\(configuration.wifiOff), on=\(configuration.wifiOn)")
        print("Bluetooth automatic: off=\(configuration.bluetoothOff), on=\(configuration.bluetoothOn)")
        print("Events: system sleep=\(configuration.systemSleep), system wake=\(configuration.systemWake), display sleep=\(configuration.displaySleep), display wake=\(configuration.displayWake), screen saver start=\(configuration.screensaverStart), screen saver stop=\(configuration.screensaverStop)")
        print("blueutil: \(blueutilPath() ?? "not found")")
    }
}

final class RadioWatch {
    let controller: RadioController
    private(set) var configuration: Configuration
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private(set) var isPaused = true

    init(configuration: Configuration) {
        self.configuration = configuration
        self.controller = RadioController(configuration: configuration)
    }

    func start() {
        resume()
        print("pgRadioWatch is monitoring; use its menu bar icon to control it.")
        controller.printStatus()
    }

    func pause() {
        guard !isPaused else { return }
        isPaused = true
        removeObservers()
    }

    func resume() {
        guard isPaused else { return }
        isPaused = false
        refreshObservers()
    }

    func restart() {
        pause()
        resume()
    }

    func set(_ setting: RuntimeSetting, enabled: Bool) {
        switch setting {
        case .wifi:
            configuration.wifi = enabled
            configuration.wifiOff = enabled
            configuration.wifiOn = enabled
        case .bluetooth:
            configuration.bluetooth = enabled
            configuration.bluetoothOff = enabled
            configuration.bluetoothOn = enabled
        case .wifiOff: configuration.wifiOff = enabled
        case .wifiOn:
            configuration.wifiOn = enabled
            if enabled { configuration.wifi = true }
        case .bluetoothOff: configuration.bluetoothOff = enabled
        case .bluetoothOn:
            configuration.bluetoothOn = enabled
            if enabled { configuration.bluetooth = true }
        case .systemSleep: configuration.systemSleep = enabled
        case .systemWake: configuration.systemWake = enabled
        case .displaySleep: configuration.displaySleep = enabled
        case .displayWake: configuration.displayWake = enabled
        case .screensaverStart: configuration.screensaverStart = enabled
        case .screensaverStop: configuration.screensaverStop = enabled
        }
        configuration.save()
        controller.configuration = configuration
        refreshObservers()
    }

    func setWiFiDevice(_ device: String) {
        configuration.wifiDevice = device
        configuration.save()
        controller.configuration = configuration
    }

    func setRadios(on: Bool) {
        controller.set(on: on)
    }

    private func refreshObservers() {
        removeObservers()
        guard !isPaused else { return }

        // macOS posts these notifications on its main run loop.
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        if configuration.displaySleep {
            observers.append((workspaceCenter, workspaceCenter.addObserver(
                forName: NSWorkspace.screensDidSleepNotification,
                object: nil,
                queue: .main
            ) { [controller] _ in controller.set(on: false, automatic: true) }))
        }
        if configuration.displayWake {
            observers.append((workspaceCenter, workspaceCenter.addObserver(
                forName: NSWorkspace.screensDidWakeNotification,
                object: nil,
                queue: .main
            ) { [controller] _ in controller.set(on: true, automatic: true) }))
        }
        if configuration.systemSleep {
            observers.append((workspaceCenter, workspaceCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [controller] _ in controller.set(on: false, automatic: true) }))
        }
        if configuration.systemWake {
            observers.append((workspaceCenter, workspaceCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [controller] _ in controller.set(on: true, automatic: true) }))
        }

        if configuration.screensaverStart || configuration.screensaverStop {
            // Screen saver events use DistributedNotificationCenter rather than NSWorkspace.
            let center = DistributedNotificationCenter.default()
            if configuration.screensaverStart {
                observers.append((center, center.addObserver(
                    forName: Notification.Name("com.apple.screensaver.didstart"),
                    object: nil,
                    queue: .main
                ) { [controller] _ in controller.set(on: false, automatic: true) }))
            }
            if configuration.screensaverStop {
                observers.append((center, center.addObserver(
                    forName: Notification.Name("com.apple.screensaver.didstop"),
                    object: nil,
                    queue: .main
                ) { [controller] _ in controller.set(on: true, automatic: true) }))
            }
        }

    }

    private func removeObservers() {
        for (center, observer) in observers {
            center.removeObserver(observer)
        }
        observers.removeAll()
    }
}

enum RuntimeSetting: String {
    case wifi
    case bluetooth
    case wifiOff
    case wifiOn
    case bluetoothOff
    case bluetoothOn
    case systemSleep
    case systemWake
    case displaySleep
    case displayWake
    case screensaverStart
    case screensaverStop
}

@MainActor
final class StatusMenuController: NSObject {
    private let watch: RadioWatch
    private let statusItem: NSStatusItem

    init(watch: RadioWatch) {
        self.watch = watch
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "antenna.radiowaves.left.and.right",
                accessibilityDescription: "Radio Watch"
            )
            button.toolTip = "Radio Watch"
            if button.image == nil { button.title = "Radio" }
        }
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let state = NSMenuItem(
            title: watch.isPaused ? "Monitoring paused" : "Monitoring active",
            action: nil,
            keyEquivalent: ""
        )
        state.isEnabled = false
        menu.addItem(state)

        let pauseTitle = watch.isPaused ? "Resume Monitoring" : "Pause Monitoring"
        menu.addItem(item(pauseTitle, action: #selector(toggleMonitoring)))
        menu.addItem(item("Restart Monitoring", action: #selector(restartMonitoring)))
        menu.addItem(.separator())

        menu.addItem(submenu("Wi-Fi", settings: [
            ("Manage Wi-Fi", .wifi, watch.configuration.wifi),
            ("Turn off on events", .wifiOff, watch.configuration.wifiOff),
            ("Turn on on events", .wifiOn, watch.configuration.wifiOn)
        ]))
        let deviceMenu = NSMenuItem(title: "Wi-Fi interface: \(watch.configuration.wifiDevice)…", action: #selector(changeWiFiDevice), keyEquivalent: "")
        deviceMenu.target = self
        menu.addItem(deviceMenu)

        menu.addItem(submenu("Bluetooth", settings: [
            ("Manage Bluetooth", .bluetooth, watch.configuration.bluetooth),
            ("Turn off on events", .bluetoothOff, watch.configuration.bluetoothOff),
            ("Turn on on events", .bluetoothOn, watch.configuration.bluetoothOn)
        ]))
        menu.addItem(submenu("Events", settings: [
            ("System sleep", .systemSleep, watch.configuration.systemSleep),
            ("System wake", .systemWake, watch.configuration.systemWake),
            ("Display sleep", .displaySleep, watch.configuration.displaySleep),
            ("Display wake", .displayWake, watch.configuration.displayWake),
            ("Screen saver start", .screensaverStart, watch.configuration.screensaverStart),
            ("Screen saver stop", .screensaverStop, watch.configuration.screensaverStop)
        ]))
        menu.addItem(.separator())
        menu.addItem(item("Turn Enabled Radios On Now", action: #selector(turnRadiosOn)))
        menu.addItem(item("Turn Enabled Radios Off Now", action: #selector(turnRadiosOff)))
        menu.addItem(.separator())
        menu.addItem(item("Help…", action: #selector(showHelp)))
        menu.addItem(item("Quit Radio Watch", action: #selector(quit)))
        statusItem.menu = menu
    }

    private func item(_ title: String, action: Selector) -> NSMenuItem {
        let menuItem = NSMenuItem(title: title, action: action, keyEquivalent: "")
        menuItem.target = self
        return menuItem
    }

    private func submenu(
        _ title: String,
        settings: [(String, RuntimeSetting, Bool)]
    ) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        for (label, setting, enabled) in settings {
            let menuItem = item(label, action: #selector(toggleSetting(_:)))
            menuItem.representedObject = setting.rawValue
            menuItem.state = enabled ? .on : .off
            submenu.addItem(menuItem)
        }
        parent.submenu = submenu
        return parent
    }

    @objc private func toggleMonitoring() {
        if watch.isPaused { watch.resume() } else { watch.pause() }
        rebuildMenu()
    }

    @objc private func restartMonitoring() {
        watch.restart()
        rebuildMenu()
    }

    @objc private func toggleSetting(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let setting = RuntimeSetting(rawValue: rawValue)
        else { return }
        watch.set(setting, enabled: sender.state != .on)
        rebuildMenu()
    }

    @objc private func changeWiFiDevice() {
        let alert = NSAlert()
        alert.messageText = "Wi-Fi interface"
        alert.informativeText = "Enter the network interface used by networksetup, such as en0 or en1."
        let field = NSTextField(string: watch.configuration.wifiDevice)
        field.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let device = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !device.isEmpty else { return }
        watch.setWiFiDevice(device)
        rebuildMenu()
    }

    @objc private func turnRadiosOn() {
        watch.setRadios(on: true)
    }

    @objc private func turnRadiosOff() {
        watch.setRadios(on: false)
    }

    @objc private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "Radio Watch Help"
        alert.informativeText = Configuration.usage()
        alert.addButton(withTitle: "Close")
        alert.runModal()
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

@main
@MainActor
struct pgRadioWatch {
    static func main() {
        // Parse once so every one-shot and monitor mode uses the same configuration.
        var arguments = Arguments(configuration: Configuration.loadSaved())
        do {
            try arguments.parse(Array(CommandLine.arguments.dropFirst()))
        } catch {
            print(error)
            print(Configuration.usage())
            exit(64)
        }

        let controller = RadioController(configuration: arguments.configuration)
        // Dispatch to the requested one-shot operation or start long-running monitoring.
        switch arguments.action {
        case .on:
            controller.set(on: true)
        case .off:
            controller.set(on: false)
        case .status:
            controller.printStatus()
        case .run:
            let application = NSApplication.shared
            application.setActivationPolicy(.accessory)
            let watch = RadioWatch(configuration: arguments.configuration)
            let statusMenu = StatusMenuController(watch: watch)
            watch.start()
            withExtendedLifetime(statusMenu) {
                application.run()
            }
        }
    }
}
