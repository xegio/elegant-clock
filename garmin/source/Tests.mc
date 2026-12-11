// Checks the watch's clock math against core/test-vectors.json (made by
// tools/make_tests.py). Run in the simulator: monkeydo <prg> <device> -t
// Each row: h, m, s, hourA, minA, secA, dialA, glowGB, then numeral 10's angle, red,
// green and scale.
import Toybox.Lang;
import Toybox.Test;

(:test)
module ClockMathTests {
    const VECTORS = [
        [0, 0, 0, 0, 0, 0, 0, 70, 300, 102, 102, 0.7167],
        [3, 0, 0, 45, 45, 45, 315, 70, 255, 54, 54, 0.2917],
        [6, 0, 0, 90, 90, 90, 270, 70, 210, 67, 67, 0.4333],
        [9, 0, 0, 135, 135, 135, 225, 70, 165, 182, 90, 0.8583],
        [12, 0, 0, 180, 180, 180, 180, 70, 120, 102, 102, 0.7167],
        [15, 0, 0, 225, 225, 225, 135, 70, 75, 54, 54, 0.2917],
        [18, 0, 0, 270, 270, 270, 90, 70, 30, 67, 67, 0.4333],
        [21, 0, 0, 315, 315, 315, 45, 70, 345, 182, 90, 0.8583],
        [0, 0, 0, 0, 0, 0, 0, 70, 300, 102, 102, 0.7167],
        [3, 0, 0, 45, 45, 45, 315, 70, 255, 54, 54, 0.2917],
        [6, 0, 0, 90, 90, 90, 270, 70, 210, 67, 67, 0.4333],
        [9, 0, 0, 135, 135, 135, 225, 70, 165, 182, 90, 0.8583],
        [12, 0, 0, 180, 180, 180, 180, 70, 120, 102, 102, 0.7167],
        [15, 0, 0, 225, 225, 225, 135, 70, 75, 54, 54, 0.2917],
        [18, 0, 0, 270, 270, 270, 90, 70, 30, 67, 67, 0.4333],
        [21, 0, 0, 315, 315, 315, 45, 70, 345, 182, 90, 0.8583],
        [3, 7, 0, 46.75, 88.75, 46.75, 313.25, 255, 253.25, 53, 53, 0.2751],
        [12, 30, 0, 187.5, 7.5, 187.5, 172.5, 255, 112.5, 94, 94, 0.6458],
        [14, 15, 0, 213.75, 303.75, 213.75, 146.25, 255, 86.25, 63, 63, 0.3979],
        [17, 42, 0, 265.5, 157.5, 265.5, 94.5, 255, 34.5, 62, 62, 0.3908],
        [0, 0, 1, 0.0042, 0.1042, 6.0042, 359.9958, 73, 299.9958, 102, 102, 0.7166],
        [9, 59, 45, 149.9375, 148.4375, 59.9375, 210.0625, 116, 150.0625, 253, 69, 0.9994],
        [10, 0, 30, 150.125, 153.125, 330.125, 209.875, 162, 149.875, 253, 69, 0.9988],
        [23, 59, 59, 359.9958, 359.8958, 353.9958, 0.0042, 73, 300.0042, 102, 101, 0.7167]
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
