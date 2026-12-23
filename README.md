# pgRadioWatch

pgRadioWatch is a macOS Swift command-line daemon that optionally turns Wi-Fi and/or Bluetooth off for sleep/display/screen-saver events and optionally back on for their corresponding return events.

Each radio can be controlled independently for automatic off and on actions. Each system sleep, system wake, display sleep, display wake, screen-saver start, and screen-saver stop event can also be enabled or disabled independently.

## Requirements

- macOS 13 or later
- Xcode Command Line Tools (`xcode-select --install`)
- Optional: [blueutil](https://formulae.brew.sh/formula/blueutil) for Bluetooth control (`brew install blueutil`)

Wi-Fi changes require permission and may require an administrator. Bluetooth control is done through `blueutil`.

## Build

`Package.swift` is the Swift Package Manager manifest. It is required for `swift build`, `swift test`, and reproducible package builds; keep it in the repository.

```sh
swift build -c release
cp .build/release/pgRadioWatch ./pgRadioWatch
```

The standalone executable is `pgRadioWatch` in the project root after copying.

## Run

```sh
./pgRadioWatch
```

When started in monitor mode, pgRadioWatch adds an antenna icon to the menu bar. Use it to pause, resume, or restart monitoring; manage Wi-Fi or Bluetooth and their event triggers; change the Wi-Fi interface; or turn enabled radios on or off immediately. Turning radio management off disables both of its automatic event directions; turning it back on enables both. Checking a radio’s “Turn on on events” option also enables management for that radio. The icon shows “Radio Watch” on hover. **Help…** displays command-line usage, and **Quit Radio Watch** stops the app for the current login; a LaunchAgent with `RunAtLoad` starts it again at the next login. Menu changes are saved under `~/Library/Application Support/pgRadioWatch/settings.json` and load again at the next start. Stop a manually launched copy with Control-C.

Useful command-line options:

```sh
./pgRadioWatch --status
./pgRadioWatch --on
./pgRadioWatch --off
./pgRadioWatch --no-wifi
./pgRadioWatch --no-bluetooth
./pgRadioWatch --no-wifi-off
./pgRadioWatch --no-wifi-on
./pgRadioWatch --no-bluetooth-off
./pgRadioWatch --no-bluetooth-on
./pgRadioWatch --no-system-sleep
./pgRadioWatch --no-system-wake
./pgRadioWatch --no-display-sleep
./pgRadioWatch --no-display-wake
./pgRadioWatch --no-screensaver-start
./pgRadioWatch --no-screensaver-stop
./pgRadioWatch --wifi-device en1
./pgRadioWatch --help
```

By default both radios and all events are controlled. Sleep/display notifications can overlap; repeated changes are harmless. Automatic directional options affect event handling; explicit `--on` and `--off` commands always attempt to set enabled radios.

## Login item / launchd

For automatic startup at login, save a file as `~/Library/LaunchAgents/com.example.pgradiowatch.plist`. Replace `/Users/yourname/bin/pgRadioWatch` with the absolute path to your executable. Any command-line options can be added as more strings after the executable in `ProgramArguments`.

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.example.pgradiowatch</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Users/yourname/bin/pgRadioWatch</string>
        <string>--no-wifi-on</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
</dict>
</plist>
```

Load it for the current login with:

```sh
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.example.pgradiowatch.plist
```

The service name used by `launchctl` is the value of `Label` in the plist. Check whether it is running with `launchctl print gui/$(id -u)/com.example.pgradiowatch`; if it is already loaded, restart it with `launchctl kickstart -k gui/$(id -u)/com.example.pgradiowatch` instead of bootstrapping it again.

This restarts the agent after an unsuccessful exit, while a normal **Quit Radio Watch** exit stays stopped until the next login. The menu bar controls remain available while the agent runs. macOS privacy prompts may be required.

## Tests

```sh
swift test
```

## Privacy and safety

pgRadioWatch Original Content (C) PG Service 2026 certain other content: Copilot (edited by PG Service). This project only invokes local `networksetup` and optional `blueutil`; it sends no radio or system data anywhere. All events are handled locally. **USE WITH CAUTION**: Turning Wi-Fi off can disconnect SSH, remote sessions, and network-dependent services.
