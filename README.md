<p align="center">
  <img src="Assets/Readme/icon.png" width="112" alt="The Sýna icon: the case in ink outline on a cream tile, with a yellow dot">
</p>

<h1 align="center">Sýna</h1>

<p align="center">
  <strong>A presentation remote in your AirPods case, by Heyra.</strong><br>
  Tap the closed case to change slides. Aim it to move a laser dot.
</p>

Sýna is Old Norse for "to show". It is built on the open-source
[AirPointer](https://github.com/musubipapi/airpointer) by Andy Gao (MIT License),
with a clicker mode, configurable gestures, a laser dot and back-tap training
added. See [Credits](#credits).

## Status

Sýna is an experiment. Use it for fun and for low-stakes talks, and keep a
normal clicker or the keyboard as a backup.

- **Tested by one person.** It has run on one Mac with one pair of AirPods Pro 3
  and one pair of AirPods 4 with ANC. Other models are recognized but not tested.
  See [Requirements](#requirements).
- **macOS only.** There is no Windows, Linux or iPhone version.
- **No download.** You build it yourself with Xcode. An Apple Development
  certificate is needed to keep the Accessibility permission across rebuilds.
  The app is not notarized.
- **Sessions last about 30 minutes.** The AirPods firmware ends them, not the
  app. Open and close the lid to continue. See
  [Known limitations](#known-limitations).
- **It can change your AirPods.** Read [Before you use it](#before-you-use-it)
  first.
- **It can break with any update.** It reads motion over an undocumented AirPods
  channel and uses a private macOS call for the cursor size. A macOS or AirPods
  firmware update can stop it working without warning.
- **Taps are tuned on one person.** If taps miss or hit the wrong side, run
  Settings > Teach Tap.
- **Not tested on purpose:** force quit, sleep, lost Bluetooth, or calls during a
  session.

To report a problem, open an issue in this repository. Include the `native.log`
from the session folder (see [Data on your Mac](#for-developers)) and say which
AirPods and macOS version you use.

## Before you use it

| Effect | What happens |
|---|---|
| **Case data (Pro 2/3)** | Ending a session uses up the diagnostic data stored on the case. |
| **AirPods settings (Pro 2/3)** | Some AirPods connection settings stay as the session set them. We do not know yet if this change, or the case data change, lasts after the Bluetooth link resets. |
| **Audio** | Audio is moved off the AirPods during a session. Pro 2/3 connections also drop their Bluetooth link for a moment. Do not connect during a call. |
| **Microphone** | During a session, the app keeps Mac sound and the microphone off all AirPods. It restores them when the session ends. After a force quit, it restores them when you next open the app, if the AirPods are still connected. |
| **Silent audio (Pro 2/3)** | During a session, the app plays silence to the AirPods to keep their audio link active. You do not hear it. |
| **Cursor size** | A cursor smaller than 2× grows to 2× while you point. It returns to its size when you pause or disconnect. After a force quit, it returns when you next open the app. This uses a private macOS call. |

## Requirements

| Item | Status |
|---|---|
| AirPods Pro 3, macOS 26, Apple Silicon | Tested on one Mac with one pair |
| macOS 27 | Builds with no warnings and passes the offline checks; not tested with AirPods |
| AirPods 4 with ANC | Tested on one Mac with one pair |
| AirPods Pro 2 (Lightning and USB-C) | Recognized, not tested |
| AirPods 4 | Recognized, not tested |
| AirPods Pro 1 | Experimental, Tested on one Mac with one pair |
| AirPods paired with your Mac | Required |
| Xcode | Required to build |

Normal connect and disconnect have run many times on that Mac and pair. These
cases have not been tested on purpose:

- Force quit during a session
- Sleep and wake during a session
- Bluetooth lost during a session
- Calls and audio during and after a session

## Build and run

```sh
zsh ./install.sh
```

`install.sh` builds with your Apple Development certificate, runs the checks and
installs the app in `/Applications`. Signing with a real certificate keeps the
Accessibility permission across rebuilds. `zsh ./build.sh` builds `Sýna.app` in
this folder with an ad-hoc signature instead.

The build also runs `--self-test` and the tap check. The other offline checks are
under [For developers](#for-developers). Do not build during a pointer session.

If Sýna does not appear in the Accessibility list after a rebuild, run:

```sh
tccutil reset Accessibility io.heyra.syna
```

## Set it up

The first time you open the app, setup has four steps.

1. **Allow:** Drag Sýna into the Accessibility list. This lets it move the
   cursor and click.
2. **Connect:** Open the lid, close the lid, set the case down for a moment, and
   turn it upright.
3. **Calibrate:** Point at three dots to show the app where your screen is.
4. **Tap:** Tap the front of the case three times, then the back three times.

## Use it

Press **fn ⌃** in any app to connect. Press it again to pause or resume. To use a
different shortcut, go to Settings.

| To | Do this |
|---|---|
| Click | Tap the front of the case. |
| Double-click | Tap the front twice. |
| Right-click | Tap the back of the case. |
| Drag | Tap the front three times to pick up, move the case, then tap once to drop. |
| Scroll | Turn the case like a key. Turn further to scroll faster. Turn back to stop. |

Drag lock, back tap and twist to scroll each have a switch in Settings. While drag
lock is on, a double-click waits about 0.4 seconds for a third tap, so it does not
open a file or zoom a window before you can drag it.

### Present slides

When Keynote or PowerPoint is playing a slideshow in front, taps change slides
instead of clicking:

| Tap | Slide |
|---|---|
| Once | Next (Page Down). It changes after 0.4 s, in case a second tap follows. |
| Twice quickly | Previous (Page Up) |

The cursor keeps moving over the slides, so you can still point at them. There is
nothing to turn on. In any other window, a tap clicks.

To use the case like a store-bought clicker, turn on **Clicker mode** in Settings.
The cursor then stays still and does not grow. You choose what each tap and twist
does, under Settings > Present:

| Gesture | Default |
|---|---|
| Tap the front | Next slide (Page Down), at once |
| Tap the front twice | Nothing |
| Tap the front three times | Nothing |
| Tap the back | Previous slide (Page Up) |
| Tap the back twice | Black screen (B) |
| Tap the back three times | Laser dot on or off |
| Twist right | Nothing |
| Twist left | Nothing |

Each gesture can also be set to white screen (W), start slideshow (⌥⌘P in Keynote,
⇧⌘Return in PowerPoint), end slideshow (Esc), or nothing. While the laser dot is on,
moving the case moves a red dot over the slides instead of the cursor.

A side with only a single tap set acts at once. Giving a side a double or triple tap
makes its single tap wait 0.4 seconds to count the taps. Outside a slideshow, B and W
type letters.

On the tested AirPods, a session ends about 30 minutes after the lid closes. To
continue, open and close the lid. Sýna shows a reminder 25 minutes after the lid
closes. See [Known limitations](#known-limitations).

<details>
<summary><strong>The connect steps as a chart</strong></summary>

```mermaid
flowchart TD
    Start(["Press Connect or fn ⌃"]) --> Open["Open the lid"]
    Open --> Close["Close the lid"]
    Close --> Saved{"Sensor offset<br/>saved?"}
    Saved -->|"No"| Hold["Set the case down"]
    Saved -->|"Yes"| Turn["Turn the case upright"]
    Hold --> Turn
    Turn --> Edges{"Screen edges<br/>saved?"}
    Edges -->|"No"| Dots["Point at three dots"]
    Edges -->|"Yes"| Pointing(["Pointing"])
    Dots --> Pointing
    Pointing -->|"fn ⌃"| Paused(["Paused"])
    Paused -->|"fn ⌃"| Pointing
```

</details>

## Known limitations

**Sessions end about 30 minutes after the lid closes.** The app does not set this
limit. At that point motion stops, and the AirPods stay unreachable until you open
the lid. To continue, open and close the lid. In one test, reconnecting with the lid
closed did not reset the limit.

The likely cause is timer `0x63` in the earbud firmware. We found it by reading
`rkof.bin` (H2, version 9A348), the firmware image for the tested AirPods Pro 3:

| Address | What it does |
|---|---|
| `0x17d2a4` | Builds a status mask. It starts the timer if the mask is nonzero, the state check passes and the timer is not already running. It cancels the timer if the mask is zero. |
| `0x17d326` | Loads the timer's length: 1,800,000 ms, or 30 minutes. |
| `0x17d294` | The state check: the firmware's dock state equals 6. This probably means docked with the lid closed. |
| `0x17cddc` | Runs when the timer ends. It checks the state again, then calls a fatal assert that does not return. |

Measured sessions ended at the same time, about 1,805 seconds after the lid closed.
This comes from reading the firmware and from those timings. No live capture has
confirmed it yet.

## Troubleshooting

| Problem | What to do |
|---|---|
| The app does not connect | Turn off Bluetooth on your iPhone. Your iPhone can hold the AirPods. |
| "Connecting" does not end | Open the lid and keep it open until the app tells you to close it. |
| The pointer lags or motion stops | Make sure no other app, such as OBS or a browser call, uses the AirPods as a microphone. |
| The pointer stutters just after you connect | This is normal for about 20 seconds. |
| "Set it down" takes a long time | Use a firm, flat surface and do not touch the case. |
| Taps do not click | Go to Settings > Teach Tap. Do this again if you change how you hold the case. |
| A back tap clicks, or a front tap right-clicks | Go to Settings > Teach Tap. It learns three front taps, then three back taps. If the back taps push too much like the front ones, it asks you to tap the back again. |
| Pages scroll when you only meant to point | Turn off twist to scroll in Settings, and include the `scroll` lines from the session log when you report it. |
| Double-clicks feel slow | Turn off drag lock in Settings. |

## How it works

```mermaid
flowchart LR
    subgraph AirPods["AirPods Pro in the closed case"]
        Sensors["Motion sensors"]
    end

    subgraph Helpers["Helper programs"]
        Restore["ClosedCaseRestore<br/>brings the Bluetooth link up"]
        Motion["ClosedCaseMotion<br/>starts the sensors and<br/>keeps the case awake"]
    end

    subgraph App["Sýna app"]
        Session["ClosedCaseSession<br/>runs the session"]
        Math["Orientation.js<br/>motion to screen position"]
        Tap["ClosedCaseTap<br/>finds taps"]
        Guard["AudioOutputGuard<br/>keeps sound off the AirPods"]
        UI["Window, menu bar,<br/>notch and setup"]
    end

    Mac["macOS<br/>moves the cursor and clicks"]

    Restore -->|"checks the link"| Sensors
    Sensors -->|"Bluetooth"| Motion
    Motion -->|"motion data, through a pipe"| Session
    Session -->|"heartbeat, every second"| Motion
    Session --> Math
    Session --> Tap
    Math -->|"cursor position"| Mac
    Tap -->|"click"| Mac
    Session --> Guard
    UI <-->|"state and commands"| Session
```

1. **Connect:** `ClosedCaseRestore` makes sure the AirPods' ordinary Bluetooth link
   is up. `ClosedCaseMotion` then reconnects them once, because the motion channel
   only answers just after a connection.
2. **Stream:** `ClosedCaseMotion` starts the sensors and sends paced requests to
   keep the closed case awake. It sends the motion data to the app.
3. **Keep alive:** The app sends a heartbeat every second. If the app stops, the
   helper stops the sensors and releases what it holds.
4. **Point:** `Orientation.js` calculates the case's orientation and converts it to
   a screen position.
5. **Click:** `ClosedCaseTap` looks for a sudden movement in the direction of a tap.
   If it finds one, the app clicks and plays a short sound on the Mac. A second
   detector looks for the opposite push, a tap on the back, and right-clicks. The case
   rocks back after every tap, so a push from the other side within 0.35 seconds is
   ignored. `DragLock` turns three quick taps into a held button.
6. **Scroll:** `TwistScroll` measures the turn about the pointing direction from a
   resting twist that follows your grip. A scroll starts only when the case turns at
   least 8° within 0.3 seconds, much more than the aim moves, and reaches 20° from
   that rest. It stops within 12°. Sweeping the pointer rolls the wrist too, but the
   aim moves more than the twist, so it does not scroll.

If motion stops for less than two seconds, the pointer stops and then continues.
If motion stops for longer, the pointer pauses and continues when motion returns.

## Project layout

```text
Sources/
  AirPointer/          The app (the source folder keeps its original name)
    App/               Startup, the link to the windows, and the shortcut
    Session/           The session, motion math, taps, drag lock, scrolling, audio
                       guard, cursor size
    Interface/         The window, menu bar, notch, setup and Tap Test
    Checks/            Window and pose checks; other checks sit beside their code
  ClosedCaseMotion/    The helper, with native H2 and system H1 motion inputs
  ClosedCaseRestore/   The helper that brings the Bluetooth link up
Tests/                 Recorded taps and handling for the tap check
Assets/                Images, sounds and the 3D case model
Scripts/               Make the case and README images
Docs/                  The design system
build.sh               Builds Sýna.app and runs the checks
```

`Sources/ClosedCaseMotion/CaseSustainedRenewal.m` lists the helper's exit codes at
the top. [Docs/DESIGN-SYSTEM.md](Docs/DESIGN-SYSTEM.md) has the rules for the
interface. [Assets/README.md](Assets/README.md) explains the images and sounds.

## For developers

<details>
<summary><strong>Data on your Mac</strong></summary>

The app keeps its data in `~/Library/Application Support/Syna/`. It does not
send any of this anywhere.

| File | Contents |
|---|---|
| `closed-case-target.txt` | The AirPods to use |
| `closed-case-grip.json` | Saved screen edges |
| `closed-case-sensor-calibration.json` | Saved sensor offset, kept for one week |
| `PointerSessions/` | Logs from the newest ten sessions |
| `TapTests.jsonl` | Tap Test scores |
| `TapRecordings/` | Tap recordings, kept until you delete them |

During a session, the app's preferences also save which audio devices it moved.
The saved names include the AirPods' Bluetooth address.

In a session's `native.log`:

- `STEP` lines show the time of each connection step.
- `HOLD` lines show the motion count so far and its delay, about once a second.
- `tap` lines explain each tap.
- `drag` lines show each pick-up and drop.
- `scroll` lines show why each scroll started, and why a twist did not scroll.
- The `EXIT` line shows why the session ended.

</details>

<details>
<summary><strong>Tap Test</strong></summary>

Taps are tuned on one person so far, so your score may differ.

Connect, then go to **File > Developer > Tap Test**. The test takes about 75
seconds and tells you when to tap.

To also save a session's raw motion, run this before you connect. The recording has
no size limit. Expect roughly 20 MB for a 30-minute session.

```sh
defaults write io.heyra.syna recordMotion -bool true
```

</details>

<details>
<summary><strong>Tap recordings</strong></summary>

A tap recording saves raw motion with a known answer, so changes to tap detection
can be measured on real taps instead of guessed.

With the closed case connected and calibrated (pointing can be on or off), go to **File > Developer > Record Taps**. It takes
about four minutes:

1. 12 front taps, then 12 back taps, one on each cue.
2. 16 cues that switch between front and back at random.
3. 10 more of those after you change your grip.
4. 6 double taps, alternating front and back.
5. 30 seconds of handling the case, then 30 seconds of talking with your hands, with
   no taps.

Taps click nothing and play no sound while it records. Each recording is a folder in
`TapRecordings/` with three files:

- `motion.csv` holds the rows the tap detectors saw.
- `events.jsonl` holds every accepted tap with its push and how well it lined up with
  each learned direction, every turned-down jolt, and the start of each stretch.
- `manifest.json` holds the script, the learned directions and the live score.

To replay every recording through the tap detectors as they are now and score them:

```sh
Sýna.app/Contents/MacOS/Syna --replay-taps
```

Pass one or more recording folders to replay only those. The score counts found,
missed, wrong-side and extra taps on the cues, and false taps in the stretches without
taps. It also shows how closely the taps lined up with the learned directions.

</details>

<details>
<summary><strong>Offline checks</strong></summary>

These checks do not use Bluetooth. `--check-home` opens real windows, so run it on
a logged-in Mac.

```sh
Sýna.app/Contents/MacOS/Syna --self-test
Sýna.app/Contents/MacOS/Syna --check-home
Sýna.app/Contents/MacOS/Syna --check-pointer-settings
Sýna.app/Contents/MacOS/Syna --check-closed-case-native
Sýna.app/Contents/MacOS/Syna --check-audio-output-policy
Sýna.app/Contents/MacOS/Syna --check-closed-case-tap Tests/TapFixtures.csv
Sýna.app/Contents/Resources/ClosedCaseMotion.bin --self-test
```

</details>

## Uninstall

Quit Sýna, delete this folder, then run:

```sh
rm -rf ~/Library/Application\ Support/Syna
defaults delete io.heyra.syna
tccutil reset Accessibility io.heyra.syna
tccutil reset BluetoothAlways io.heyra.syna
```

## Credits

Sýna is built on [AirPointer](https://github.com/musubipapi/airpointer), MIT License,
Copyright (c) 2026 Andy Gao. The sounds use parts of cuelume, MIT License,
Copyright (c) 2026 Daniel Belyi. AirPods is a trademark of Apple Inc. Sýna is not
made or endorsed by Apple.

## License

The code uses the [MIT License](LICENSE). The license does not cover `Assets/`.
The icon and the case images are Heyra's own art, and the sounds have their own
license. See [Assets/LICENSE.md](Assets/LICENSE.md).
