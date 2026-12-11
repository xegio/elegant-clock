# Elegant Clock

*Prepared by [Beast], 2026*

The 24-Hour Convergence Clock: an analog clock whose hour, minute and second hands all land on the current hour's numeral at the top of every hour, 24 times a day. The hour hand turns +15°/h while the dial turns −15°/h, so each hour's numeral comes round to meet the hands. AM/PM reads from the dial (12 at the top at midnight, at the bottom at noon), a red spotlight follows the hour hand, and the hands glow red in the minute either side of the hour.

![Pebble preview](pebble/screenshots/preview-sheet.png)

![Garmin preview](garmin/screenshots/preview-sheet.png)

## Layout

| Folder | What it is | State |
|---|---|---|
| `spec/` | The specification every version follows | Done |
| `core/` | The shared clock math (`clock.js`) and `test-vectors.json` | Done |
| `pebble/` | Pebble watch face, C, all seven Pebble models | Builds with Pebble SDK 4.44 in GitHub Actions, with emulator screenshots; math checked against the vectors |
| `garmin/` | Garmin Connect IQ watch face, Fenix 7 family, with eight spots for data fields | Written and math checked against the vectors; not yet compiled with Garmin's SDK |

Room is left for iOS, macOS, PC and Apple Watch versions, each in its own folder.

## One definition of the clock

Every version must produce the same hand angles, dial rotation, numeral colors and glow as `core/clock.js`. `core/make-vectors.mjs` writes `core/test-vectors.json` (4,320 moments: every minute of the day, plus every second from hh:59:00 to hh:00:59), and each platform's tests compare against that file. If the clock's design changes, change `core/clock.js` and the spec first, regenerate the vectors, then update each platform until its tests pass again.

```
node core/make-vectors.mjs
```

Platforms may adapt drawing to their screens (fixed font sizes, small color palettes, battery limits on the second hand), and each platform's README lists those differences.
