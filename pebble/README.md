# Elegant Clock for Pebble

*Prepared by [Beast], 2026*

Part of the [Elegant Clock](../README.md) project. Commands below run from this `pebble/` folder.

A Pebble watch face version of the 24-Hour Convergence Clock. The hour, minute and second hands all land on the current hour's numeral at the top of every hour, because the hour hand turns +15°/h while the dial turns −15°/h. AM/PM reads from the dial: 12 at the top at midnight, at the bottom at noon. The numeral under the red arm lights up red, and the hands glow red in the minute before and after each hour.

![Preview renders](screenshots/preview-sheet.png)

These pictures come from the desktop preview renderer in `tools/preview`, not the Pebble emulator. The layout, angles and colors are the watch face's own code, but the font is a stand-in for Pebble's Gothic, so numeral shapes and exact positions will differ a little on the watch.

## Watches

Built for every current Pebble platform:

| Platform | Watch | Screen |
|---|---|---|
| gabbro | Pebble Round 2 | 260×260 round, color |
| emery | Pebble Time 2 | 200×228, color |
| chalk | Pebble Time Round | 180×180 round, color |
| basalt | Pebble Time | 144×168, color |
| flint | Pebble 2 Duo | 144×168, black and white |
| diorite | Pebble 2 | 144×168, black and white |
| aplite | Pebble Classic | 144×168, black and white |

On black-and-white watches the face keeps the layout and the size spotlight (the current hour's numeral is the biggest), but there is no red and no glow.

## Battery and the second hand

Redrawing every second costs the most battery of anything a watch face does, so the second hand shows only when it matters:

- **The convergence window:** from hh:59:00 to hh:00:59 the face redraws every second, so you can watch the hands glow and meet.
- **A wrist flick:** a tap on the accelerometer shows seconds for 30 seconds.

The rest of the time the face redraws once a minute and hides the second hand. To show seconds all the time, build with `ELEGANT_ALWAYS_SECONDS=1 pebble build`.

## Building

You need the Pebble SDK (see https://developer.repebble.com/sdk/):

```
uv tool install pebble-tool --python 3.13
pebble sdk install latest
pebble build
pebble install --emulator gabbro
```

The SDK prints a notice that using it means agreeing to Pebble's terms of use and developer license.

Build switches, read from the environment:

- `ELEGANT_ALWAYS_SECONDS=1` shows the second hand all the time.
- `ELEGANT_DEMO_TIME=HH:MM:SS` starts the face at that time of day.
- `ELEGANT_DEMO_FREEZE=1` holds the demo time still, for screenshots.

`bash tools/emulator/screenshots.sh` (add `--vnc` with no display) takes real emulator screenshots at seven times on five watches into `screenshots/emulator/`.

The GitHub Actions workflow in `../.github/workflows/pebble.yml` does all of this on every push: math check, build, emulator screenshots, and uploads the `.pbw` and screenshots as an artifact.

## Checking without the SDK

`bash tools/preview/run.sh` needs only gcc, Python 3 and Pillow. It:

1. syntax-checks `main.c` against a stand-in Pebble header,
2. compiles `face.c` for each screen and renders `screenshots/preview/`,
3. checks the watch's integer math against the shared test vectors in `../core/test-vectors.json` (every minute of the day plus every second around each hour, 4,320 times), and confirms all three hands meet the right numeral at all 24 hours.

Last run: worst hand angle error 0.011°, worst numeral color error 2 out of 255. PASS.

## Files

- `src/c/face.c` and `face.h`: the clock math (`face_state`) and drawing (`face_draw`).
- `src/c/main.c`: window, tick timer, the seconds policy, wrist flick, Timeline Quick View.
- `tools/preview/`: desktop preview renderer and math check.
- `tools/emulator/screenshots.sh`: real emulator screenshots.

## Differences from the desktop and web versions

- **Colors:** Pebble color screens have 64 colors (four levels per channel), so the smooth red-to-gray spotlight becomes three steps: the hour numeral in coral red, its neighbors in dusky rose, the rest in dark gray. Colors are rounded to the nearest level so dim numerals stay visible.
- **Numeral sizes:** Pebble has fixed font sizes, so the spec's continuous size scale becomes three sizes.
- **Hour arm:** pure red, to stand out on the watch screen.
- **Hand widths:** scaled for small screens (second 1 px, minute 3 px, hour arm 5 or 7 px).
- **Second hand:** only near the hour or after a wrist flick, as above.

## Not done yet

- Built and run in the real Pebble SDK and emulator. The SDK could not be downloaded where this was written, so the first real build happens in GitHub Actions.
- A settings page (always-on seconds, flick duration, colors) using Clay.
- Store listing assets for the Pebble app store.
