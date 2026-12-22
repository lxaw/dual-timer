# Little Interval

A pixel-art work/rest timer with an analog stopwatch, gentle synthesized clicks, and a round-by-round timeline.

Little Interval runs in its own Mac window, with a Dock icon and native menus. No browser, internet connection, or account is required.

## Build and run

Requires macOS and [Apple's Command Line Tools](https://developer.apple.com/xcode/resources/). No package manager or third-party dependencies are needed.

```sh
bash mac/build.sh
```

Double-click **dist/Little Interval.app** in Finder. You can move the app to Applications if you prefer.

To choose a different output location:

```sh
bash mac/build.sh "$HOME/Desktop/Little Interval.app"
```

## Use

- Set work and rest durations in minutes and seconds, then choose 1–20 rounds.
- Each round includes both work and rest, including the final round.
- Click **Let’s begin** to start. Use the same button to pause and resume.
- The left control resets the session; the right control skips the current interval.
- Press **Space** to start or pause when you aren’t editing a field or focused on a button.
- Use **Sound on/off** to toggle the soft clicks and transition chimes.
- Reset an active session to change its durations. Settings are remembered on this Mac.
- Mac shortcuts: **⌘ Return** starts/pauses, **⌘ N** resets, **⌘ ]** skips, and **⇧ ⌘ M** toggles sound.

The timer uses deadlines to account for elapsed time when callbacks are delayed. The Mac app keeps running when minimized and prevents idle system sleep during a running session. Pausing or resetting releases that sleep prevention. Keep the app open during your session; closing it ends the session, while retaining your settings.

## Files

- `index.html` — interface and original pixel illustrations
- `style.css` — responsive layout and styling
- `timer.js` — interval timing engine
- `app.js` — controls, Web Audio, settings storage, and stopwatch rendering
- `mac/` — native Mac application, app icon generator, and build script

The app uses the built-in macOS WebKit engine to display its bundled interface; it does not open or require a browser. The app is signed locally for this Mac, rather than notarized for public distribution.

## Validation

Run the deterministic timing tests from the repository root:

```sh
bash mac/test.sh
```

After building, a brief native app smoke test checks resource loading, rendering, controls, and the native state bridge:

```sh
"dist/Little Interval.app/Contents/MacOS/LittleInterval" --smoke-test
```

21 timing assertions and 20 headless Chrome browser assertions passed, covering phase boundaries, pause/resume, background catch-up, skipping, completion, input limits, controls, and desktop/mobile horizontal overflow.

The built Mac app also passed a native launch check for bundled resource loading, stopwatch rendering, styles, start/pause/skip/reset, sound toggling, native state updates, and sleep-prevention lifecycle. Its local code signature and application property list were verified.
