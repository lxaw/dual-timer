# Dual Timer

A compact pixel-art work/rest timer styled as a chess clock, with bold segmented displays and mechanical button clicks.

![Dual Timer with the active work timer in green and the rest timer in silver](docs/dual-timer.png)

The clock sits directly on the desktop in a transparent, borderless Mac window. It has a Dock icon and native menus. No browser, internet connection, or account is required.

## Build and run

Requires macOS and [Apple's Command Line Tools](https://developer.apple.com/xcode/resources/). No package manager or third-party dependencies are needed.

```sh
bash mac/build.sh
```

Double-click **dist/Dual Timer.app** in Finder. You can move the app to Applications if you prefer.

To choose a different output location:

```sh
bash mac/build.sh "$HOME/Desktop/Dual Timer.app"
```

## Use

- Click the gear to set work and rest durations in minutes and seconds, then choose 1–20 rounds.
- Each round includes both work and rest, including the final round.
- Click **Start** to start. Use the same button to pause and resume.
- Both clocks remain visible. Green digits and a lowered paddle identify the active side. The silver digits show the duration of the next interval.
- Press the active paddle to start or resume. While running, press it to end the current interval and switch clocks. Work and rest also switch automatically when their time expires.
- The left control resets the session; the right control skips the current interval.
- Press **Space** to start or pause when you aren’t editing a field or focused on a button.
- Use the speaker button to toggle the mechanical clicks. Completion uses a double click.
- Reset an active session to change its durations. Settings are remembered on this Mac.
- Drag either clock face, the status strip, or the bridge between the paddles to move the timer.
- Click the green **−** at the lower left or press **⌘M** to minimize. Click the Dock icon to restore the timer. The **×** closes the app and ends the session.
- Mac shortcuts: **⌘ Return** starts/pauses, **⌘ N** resets, **⌘ ]** skips, **⇧ ⌘ M** toggles sound, and **⌘ ,** opens settings.

The timer uses deadlines to account for elapsed time when callbacks are delayed. The Mac app keeps running when minimized and prevents idle system sleep during a running session. Pausing or resetting releases that sleep prevention. Keep the app open during your session; closing it ends the session, while retaining your settings.

## Files

- `index.html` — interface and original pixel illustrations
- `style.css` — responsive layout and styling
- `timer.js` — interval timing engine
- `app.js` — controls, Web Audio, settings storage, and segmented clock rendering
- `mac/` — native Mac application, app icon generator, and build script

The app uses the built-in macOS WebKit engine to display its bundled interface; it does not open or require a browser. The app is signed locally for this Mac, rather than notarized for public distribution.

## Validation

Run the deterministic timing tests from the repository root:

```sh
bash mac/test.sh
```

After building, a brief native app smoke test checks resource loading, rendering, controls, and the native state bridge:

```sh
"dist/Dual Timer.app/Contents/MacOS/Dual Timer" --smoke-test
```

The timing assertions cover phase boundaries, pause/resume, background catch-up, skipping, completion, and restart.

The chess-clock interface passed 32 additional UI and audio assertions, including paddle switching, automatic transitions, completion, input bounds, compact layout, and an offline-rendered click checked for an audible signal, no clipping, and decay to silence.

The native smoke test checks the timer controls and verifies that the Mac window is transparent and borderless. With settings closed and open, it checks where clicks land on both displays and the controls. It minimizes and restores a running timer with the minimize button and the ⌘M shortcut, using isolated test settings.
