# 24-Hour Convergence Clock — Specification

*Prepared by [Beast], 2026*

## Summary

An analog-style clock in which the hour, minute, and second hands all point at the current hour's numeral at the top of every hour. A traditional clock only does this at 12:00. This one does it 24 times a day, and the dial rotates so the numeral and the hands meet.

## How to read it

- **Hour:** the numeral under the thick red arm of the hour hand. All three hands sit on that numeral at the top of the hour.
- **Minutes:** the minute hand's clockwise angle from the red arm. 90° is :15, 180° is :30, 270° is :45.
- **Seconds:** the second hand's clockwise angle from the red arm, 6° per second.
- **AM/PM:** read from the dial orientation. At midnight the hands point straight up and the 12 is at the top. At noon the hands point straight down and the 12 is at the bottom.
- The three thin arms of the hour hand form a cross with the red arm, marking the quarter positions. Minutes and seconds are read against that cross, not against the dial.

## Mechanics

Let `h = hours + minutes/60 + seconds/3600`, measured from midnight (0–24). Angles are in degrees, 0° at the top, clockwise positive.

| Element | Angle | Rate |
|---|---|---|
| Hour hand | `15 × h` | 15°/hour, one lap per 24 h |
| Minute hand | `hour + 6 × (minutes + seconds/60)` | 375°/hour (6.25°/min), one lap per hour relative to the hour hand |
| Second hand | `hour + 6 × seconds` | 360.25°/min, one lap per minute relative to the hour hand |
| Dial rotation | `−15 × h` | −15°/hour (counterclockwise), one lap per 24 h |
| Numeral *n* (1–12) | `30 × n + dial rotation` | |

Gear ratio hour : minute : second = **1 : 25 : 1441** in the room frame, with the dial at −1.

Why it converges:

- The hour hand moves +15°/h and the dial moves −15°/h, so they close at 30°/h. That is exactly one numeral per hour.
- At each integer hour, numeral *H* sits at `30H − 15H = 15H`, which is where the hour hand is.
- The minute hand gains 360° per hour on the hour hand and the second hand gains 360° per minute, so both land on the hour hand at hh:00:00.
- The second hand also realigns with the hour hand every minute at :00 seconds. All three coincide only at the top of the hour.

Anchor positions: 00:00 hands at 0° (12 at top); 06:00 at 90°; 12:00 at 180° (12 at bottom); 18:00 at 270°.

## Dial and numerals

- Twelve numerals at 85% of the dial radius, plus twelve marker dots at 95%, all rotating with the dial.
- Each numeral is colored by its angular distance `d` (0–180°) from the hour hand's direction. This is a single continuous function with no hard color zones:
  - `base = 85 + 35·cos(d)` (120 at the hour hand, 50 opposite)
  - within 60° of the hour hand: red gains `135 × (1 − d/60)` and green/blue lose `50 × (1 − d/60)`
  - result: **(255, 70, 70)** at the hour, a neutral gray of about 102 at 60°, and **(50, 50, 50)** at 180°
  - all channels clamped to 50–255, so no numeral ever approaches white
- Font size scales from 36 pt at the hour down to about 25 pt opposite, using `opacity = max(0.15, 1 − 0.85·d/180)`.

## Hands

| Hand | Length (× dial radius) | Width | Color |
|---|---|---|---|
| Second | 0.90, 15% tail | 2 | white |
| Minute | 0.75, 15% tail | 5 | white |
| Hour, main arm | 0.55 | 10 | red `#ff3333` |
| Hour, three reference arms (+90°, +180°, +270°) | 0.90 | 2 | white |
| Center dot | — | — | red with white outline |

Dial background `#1a1a1a`, rim `#444444`.

## Convergence glow

Within one minute of the top of the hour, the minute hand, second hand, and three reference arms fade from white to red (255, 70, 70). The fade is a linear ramp over the minute before the hour and the same ramp back to white over the minute after. The numeral color and the hand color match at the hour.

## Speed modes

Buttons: 1x, 60x, 360x, 720x, 43,200x (12 hours per minute), 86,400x (24 hours per minute). 360x is the useful one for watching convergence; 3,600x was too fast for the second hand to read.

## Why it is built this way

- **Origin.** The project began as a question about when the three hands are closest together on a standard clock. Over 12 hours the hands coincide only at 12:00, and the tightest near-misses (about 0.5°) fall near 3:16 and 8:44. The spans between hours follow an exact 4:7 pattern in units of 360/719°, because the second hand laps the hour hand 719 times in 12 hours.
- **The flip.** Instead of finding the near-misses, change the gear ratios so every hour is a perfect alignment.
- **First version.** With a fixed dial, the hour hand turns 30°/h, the minute hand 390°/h, and the second hand 360.5°/min (ratio 1 : 13 : 721). All three land on each numeral, but the numerals sit in their usual places.
- **24-hour version.** Slowing the hour hand to 15°/h and counter-rotating the dial lets the numeral come to the hands. It also resolves AM/PM from the dial orientation alone, and makes the hour hand's cross a stable reference frame for reading minutes and seconds.
- **Gradient.** The red-to-gray falloff on the numerals acts as a spotlight that follows the hour hand, so the current hour is obvious without reading the hands.

## Reference implementation

`elegant_clock_v3.py`, Python 3 with tkinter, 800 px canvas, redrawn at about 60 FPS. On Homebrew Python the `python-tk` package version must match the `python3` version (for example `brew install python-tk@3.14` for Python 3.14). Check with `python3 -m tkinter`.

## Known issues and deviations

- **Speed changes jump the displayed time.** By my reading of the code, switching up from 1x jumps the display ahead by roughly the time since launch. Switching back to 1x snaps to the real current time, which works as a reset.
- **Colors differ from the original design.** The minute hand and the reference arms are white, not gray. The `draw_hour_cross` method is unused. The hour hand's red (`#ff3333`) differs slightly from the numeral red (255, 70, 70).
- **Slow-down near the hour is not implemented.** The idea was to drop to 60x for about 5 seconds either side of each hour in fast modes, as a toggle.
- **Real-time mode uses the computer's local time.** There is no time zone setting.

## Ideas not yet built

- Noon and midnight events.
- Dial brightness tied to local sunrise and sunset.
- Concentric rings for other cities (Prescott, Madrid, Sydney), each with its own solar-noon brightness gradient.
- A web version (PWA) for faster iteration, then an Android widget.
- A physical build: four motors (hour, minute, second, dial), addressable LEDs behind the numerals, a glass housing. A decorative faux PCB, an unnecessary cooling fan, and a self-cleaning dome are optional.
