# Elegant Clock for Garmin

*Prepared by [Beast], 2026*

Part of the [Elegant Clock](../README.md) project. Commands below run from this `garmin/` folder.

The 24-Hour Convergence Clock as a Connect IQ watch face, built for the Fenix 7 family first, with data fields you can place around the dial. The clock itself works exactly like the Pebble and desktop versions: the hour hand turns +15°/h, the dial −15°/h, and all the hands land on the current hour's numeral at the top of every hour.

![Preview renders](screenshots/preview-sheet.png)

These pictures come from the desktop preview in `tools/preview`, which mirrors the face's drawing code and uses its own fonts. They are not from Garmin's simulator yet (see "What's not done").

## Data fields

There are eight spots for fields, in a ring inside the numerals: top, upper right, right, lower right, bottom, lower left, left and upper left. Each spot can show any of these, or nothing:

Heart rate, steps, battery, Body Battery, stress, calories, floors climbed, intensity minutes (this week), date, temperature, next sunrise or sunset, altitude, notifications, recovery time, Pulse Ox, respiration, solar intensity, and distance today.

Out of the box the face shows the date at the top, steps on the right, battery at the bottom and heart rate on the left. Each field has a small drawn icon over its value, and big numbers shorten (12,345 steps shows as 12.3k).

### Fields and the hands

The hands sweep the whole dial, so any spot is crossed by a hand some time each hour. The fields handle that so they never fight the clock:

- **When a hand crosses a field,** the field fades to dark gray under the hand, or hides, whichever you choose.
- **From hh:59 to hh:00:59,** every field fades, and the fields near the meeting point hide, so the convergence has the dial to itself.
- **The thin quarter arms** stop short of a field instead of cutting through its text.
- **Glass tiles:** each field sits on a dark rounded tile with a thin rim and a light catch along its top edge, in the spirit of iOS 26. Where two neighboring spots are both in use, the tiles would overlap, so those fields draw plain.

### Settings

Change them in the Garmin Connect app on your phone (watch face settings), or in the face's settings menu on the watch:

- **The eight spots:** pick a field for each.
- **When a hand crosses a field:** fade it, or hide it.
- **Field color:** soft gray, white, or the hour's red.
- **Field style:** glass tiles, or plain.
- **Second hand:** off, or on after a wrist turn.

On a touchscreen Fenix 7, touching and holding a field opens the watch's own page for that data (heart rate, Body Battery, weather and so on), where the watch has one. Garmin only passes a touch and hold to a watch face, not a plain tap.

## Battery

Garmin watch faces redraw once a minute while the watch is idle, and once a second for about ten seconds after a wrist turn. The face follows that:

- **Idle:** the hour and minute hands, numerals, glow and fields update every minute. No second hand.
- **After a wrist turn:** the second hand shows, if it's turned on.

That means the glow around the hour steps once a minute while idle rather than fading smoothly. Showing the second hand all the time would need Garmin's "partial update" drawing, which has a tight power budget on these screens; it's a possible later step.

## Watches

| Watch | Device ids | Screen |
|---|---|---|
| Fenix 7S, 7S Pro | `fenix7s`, `fenix7spro` | 240×240 |
| Fenix 7, 7 Pro | `fenix7`, `fenix7pro`, `fenix7pronowifi` | 260×260 |
| Fenix 7X, 7X Pro | `fenix7x`, `fenix7xpro`, `fenix7xpronowifi` | 280×280 |

Sizes and colors are from Garmin's Connect IQ compatible-devices list. These are 64-color MIP screens (the same four levels per color as Pebble), so the face rounds its colors to those levels itself.

To add another round MIP watch with Connect IQ 4.2 or newer, add its id to `manifest.xml`. If its screen isn't 240, 260 or 280 px, add a font size line for it in `tools/fonts/make_fonts.py` and run that script. AMOLED watches (Epix, Venu, Fenix 8 AMOLED) need an always-on mode that lights few pixels to avoid burn-in, which this face doesn't have yet.

## Building

You need Garmin's Connect IQ SDK (SDK Manager, from developer.garmin.com/connect-iq) and a developer key. Garmin asks you to accept its SDK license when you download it.

```
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
monkeyc -f monkey.jungle -d fenix7 -y developer_key.der -o bin/ElegantClock.prg
connectiq &
monkeydo bin/ElegantClock.prg fenix7
```

Keep the developer key private and out of the repo: it signs the app, and the same key is needed for every update in the Connect IQ store.

The clock-math unit tests run in the simulator: build with `-t` added to `monkeyc`, then `monkeydo bin/ElegantClock.prg fenix7 -t`.

## Checking without the SDK

`python3 tools/preview/preview.py` needs only Python 3 and Pillow. It:

1. checks a Python mirror of `source/ClockMath.mc` against the shared test vectors in `../core/test-vectors.json` (4,320 times), and confirms the hands meet the right numeral at all 24 hours,
2. draws the face with its own bitmap fonts into `screenshots/preview/` and `screenshots/preview-sheet.png`.

Last run: worst angle error 0.0000°, worst numeral color error 1 out of 255. PASS.

The GitHub Actions workflow `../.github/workflows/garmin.yml` runs this on every push that touches `garmin/` or `core/`.

## Files

- `source/ClockMath.mc`: the shared clock math, ported from `../core/clock.js`.
- `source/ElegantClockView.mc`: draws the face.
- `source/Fields.mc`: what each field reads, how it shows and its icon.
- `source/Settings.mc`, `source/SettingsMenu.mc`: settings, and the on-watch menu.
- `source/ElegantClockDelegate.mc`: touch and hold a field to open its page.
- `source/Tests.mc`: unit tests from the shared vectors (made by `tools/make_tests.py`).
- `resources/`: strings and settings (made by `tools/make_settings.py`), fonts (made by `tools/fonts/make_fonts.py`), icon.
- Numerals and values use Inter SemiBold (SIL Open Font License, `tools/fonts/OFL.txt`).

## What's not done

- **Not compiled yet.** Garmin's SDK couldn't be downloaded where this was written, so the Monkey C hasn't been through the compiler or the simulator. Expect a round of small fixes on the first build.
- **Field values not checked on a watch.** Recovery time reads in hours. The complication fallbacks for Body Battery, stress and Pulse Ox need a look on a real Fenix 7.
- **Device id to check:** `fenix7xpronowifi` follows Garmin's naming and shows in the SDK Manager list, but the exact id hasn't been confirmed. If the compiler rejects it, drop that line from `manifest.xml`.
- **Permissions:** the face asks for Positioning so it can find sunrise and sunset when the weather service has no location, and SensorHistory for the fallbacks. Garmin Connect shows these when the face is installed.
- **No partial-update second hand** while idle (see Battery).
- **No AMOLED always-on mode** yet.
