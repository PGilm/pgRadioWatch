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

Stop with Control-C. Useful options:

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

For automatic startup, create a launch agent that runs the built executable and store it outside the repository, for example in `~/Library/LaunchAgents/com.example.pgradiowatch.plist`. Review the executable path and permissions before enabling it. macOS privacy prompts may be required.

## Tests

```sh
swift test
```

## Privacy and safety

pgRadioWatch Original Content (C) PG Service 2026 certain other content: Copilot (edited by PG Service). This project only invokes local `networksetup` and optional `blueutil`; it sends no radio or system data anywhere. All events are handled locally. **USE WITH CAUTION**: Turning Wi-Fi off can disconnect SSH, remote sessions, and network-dependent services.
