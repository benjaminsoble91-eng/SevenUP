# SevenUP.app

A SwiftUI Mac front end for the SevenUP engine. **Right now it's UI only.** It
runs on `MockBackend`, never touches USB or the phone, and shows a yellow
"UI preview" banner on every screen.

## Build and run

```sh
cd app
swift run              # quick run during development
./make-app.sh          # builds app/build/SevenUP.app (ad-hoc signed)
```

Requires macOS 14+ and Xcode or the Swift 5.9+ toolchain. You can also open
`app/Package.swift` in Xcode.

## Screens

| Screen | What it does | Engine command it will call |
| --- | --- | --- |
| Boot | Device status, target picker (16.1 / 17.0 / 18), one-click tethered boot | `boot ios16` |
| DFU guide | iPhone 7 timing (Side + Vol Down 8 s, then Vol Down 5 s) with countdown; stops when DFU is detected | `irecovery -m` polling |
| Install | The 10-step pipeline with per-step run/retry | `start` … `install finalize` |
| Extras | Optional, reversible add-ons: AssistiveTouch, TrollStore helper, full-system SSH, jailbreak (palera1n-style, coming soon), Home button fix (coming soon) | `assistive-touch`, `install trollstore`, … |
| Research | Kernel stage progress and the transplant survey table | `survey`, `work/targets/<build>/survey.json` |
| Log | Every command and its output, copyable | — |

## Wiring it up later

The whole engine boundary is the `SevenUPBackend` protocol in `Backend.swift`.
To connect the app, write a `RunShBackend` and pass it to `AppModel(backend:)`
in `SevenUPApp.swift`. Nothing else has to change.

- Run `./run.sh --target <build> <command>` with `Process`, and stream stdout/stderr
  into `log`. Map the engine's `say()` tones (success/warning/error) to `LogLine.Tone`.
- `deviceState()`: poll `irecovery -q` for DFU/recovery and `ideviceinfo` for normal mode.
  Only accept ProductType `iPhone9,1`.
- `survey()`: read `work/targets/<build>/survey.json`.
- `kernelProgress()`: count `"ported": true` in
  `profiles/targets/<build>/kernel-stages.json` (16.1 is 28/28).
- Typed confirmations (`INSTALL DISK1S8` and the like) must stay. Show them in a
  sheet where the user types the phrase. Never auto-answer them.
- Interactive prompts: the engine asks yes/no questions on stdin. Pipe the
  user's answers through instead of passing `--yes`-style shortcuts.
