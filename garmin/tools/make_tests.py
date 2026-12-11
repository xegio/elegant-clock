#!/usr/bin/env python3
"""Regenerate source/Tests.mc from ../core/test-vectors.json.

The rows are every third hour on the hour plus a handful of times around and between
hours; the full vector set is checked by tools/preview/check_math.py.
Run from garmin/: python3 tools/make_tests.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXTRA = [(9, 59, 45), (10, 0, 30), (14, 15, 0), (3, 7, 0), (17, 42, 0), (23, 59, 59), (0, 0, 1), (12, 30, 0)]

TEMPLATE = '''// Checks the watch's clock math against core/test-vectors.json (made by
// tools/make_tests.py). Run in the simulator: monkeydo <prg> <device> -t
// Each row: h, m, s, hourA, minA, secA, dialA, glowGB, then numeral 10's angle, red,
// green and scale.
import Toybox.Lang;
import Toybox.Test;

(:test)
module ClockMathTests {
    const VECTORS = [
@ROWS@
    ];

    function close(a, b, tol) as Boolean {
        var d = (a.toFloat() - b.toFloat()).abs();
        return d <= tol || (360.0 - d) <= tol;
    }

    (:test)
    function matchesSharedVectors(logger as Test.Logger) as Boolean {
        var ok = true;
        for (var i = 0; i < VECTORS.size(); i++) {
            var v = VECTORS[i] as Array;
            var s = ClockMath.state(v[0], v[1], v[2]);
            var good = close(s.hourA, v[3], 0.02) && close(s.minA, v[4], 0.02) && close(s.secA, v[5], 0.02)
                && close(s.dialA, v[6], 0.02) && (s.glowGB - v[7]).abs() <= 1
                && close(s.numAngle[9], v[8], 0.02) && ((s.numR[9] as Number) - v[9]).abs() <= 1
                && ((s.numGB[9] as Number) - v[10]).abs() <= 1 && close(s.numScale[9], v[11], 0.001);
            if (!good) {
                logger.error("mismatch at " + v[0] + ":" + v[1] + ":" + v[2]);
                ok = false;
            }
        }
        return ok;
    }

    (:test)
    function handsMeetEveryHour(logger as Test.Logger) as Boolean {
        for (var h = 0; h < 24; h++) {
            var s = ClockMath.state(h, 0, 0);
            var n = (h % 12 == 0 ? 12 : h % 12) - 1;
            if (!close(s.minA, s.hourA, 0.02) || !close(s.secA, s.hourA, 0.02) || !close(s.numAngle[n], s.hourA, 0.02)) {
                logger.error("hands miss at " + h + ":00");
                return false;
            }
        }
        return true;
    }
}
'''


def main():
    vectors = json.load(open(os.path.join(ROOT, "..", "core", "test-vectors.json")))
    pick = [e for e in vectors if e["t"][1] == 0 and e["t"][2] == 0][::3]
    pick += [e for e in vectors if tuple(e["t"]) in EXTRA]
    rows = []
    for e in pick:
        h, m, s = e["t"]
        ten = e["numerals"][9]
        rows.append(f"        [{h}, {m}, {s}, {e['hourA']}, {e['minA']}, {e['secA']}, {e['dialA']}, "
                    f"{e['glowGB']}, {ten['angle']}, {ten['rgb'][0]}, {ten['rgb'][1]}, {ten['scale']}]")
    with open(os.path.join(ROOT, "source", "Tests.mc"), "w") as f:
        f.write(TEMPLATE.replace("@ROWS@", ",\n".join(rows)))
    print(f"wrote source/Tests.mc with {len(rows)} rows")


if __name__ == "__main__":
    main()
