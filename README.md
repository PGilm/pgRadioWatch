# pgRadioWatch

pgRadioWatch is a macOS Swift command-line daemon that turns Wi-Fi and Bluetooth off for sleep/display/screen-saver events and back on when the Mac wakes.

## Requirements

- macOS 13 or later
- Xcode Command Line Tools (`xcode-select --install`)
- Optional: [blueutil](https://formulae.brew.sh/formula/blueutil) for Bluetooth control (`brew install blueutil`)

Wi-Fi changes require permission and may require an administrator. Bluetooth control is done through `blueutil`.

## Build

```sh
swift build -c release
cp .build/release/pgRadioWatch ./pgRadioWatch
```

## Run

```sh
./pgRadioWatch
./pgRadioWatch --status
./pgRadioWatch --on
./pgRadioWatch --off
./pgRadioWatch --no-wifi
./pgRadioWatch --no-bluetooth
./pgRadioWatch --no-screensaver
./pgRadioWatch --wifi-device en1
./pgRadioWatch --help
```

By default both radios are controlled and screen-saver events are included. Sleep/display notifications can overlap; repeated changes are harmless.

## Privacy and safety

This project only invokes local `networksetup` and optional `blueutil`; it sends no radio or system data anywhere. Turning Wi-Fi off can disconnect SSH, remote sessions, and network-dependent services.
