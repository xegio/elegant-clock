// Elegant Clock: the shared clock math, ported from core/clock.js.
// Angles are degrees, 0 = 12 o'clock, clockwise. The hour hand turns +15 deg/h and the
// dial -15 deg/h, so all hands land on the current hour's numeral at hh:00:00.
import Toybox.Lang;
import Toybox.Math;

class FaceState {
    var hourA as Float = 0.0;
    var minA as Float = 0.0;
    var secA as Float = 0.0;
    var dialA as Float = 0.0;
    var glow as Float = 0.0;          // 1.0 on the hour, 0 more than a minute away
    var glowGB as Number = 255;       // hands are (255, glowGB, glowGB)
    var numAngle as Array = new [12];  // numeral n at index n - 1
    var numR as Array = new [12];
    var numGB as Array = new [12];
    var numScale as Array = new [12];

    function initialize() {
    }
}

module ClockMath {

    function norm(a as Float) as Float {
        while (a < 0.0) {
            a += 360.0;
        }
        while (a >= 360.0) {
            a -= 360.0;
        }
        return a;
    }

    // Shortest angular distance, 0..180.
    function angDist(a as Float, b as Float) as Float {
        var d = norm((a - b).abs());
        return d > 180.0 ? 360.0 - d : d;
    }

    function clamp(v as Number, lo as Number, hi as Number) as Number {
        return v < lo ? lo : (v > hi ? hi : v);
    }

    function state(h as Number, m as Number, s as Number) as FaceState {
        var st = new FaceState();
        var total = h + m / 60.0 + s / 3600.0;            // hours since midnight

        st.hourA = norm(15.0 * total);
        st.minA = norm(15.0 * total + 6.0 * (m + s / 60.0));
        st.secA = norm(15.0 * total + 6.0 * s);
        st.dialA = norm(-15.0 * total);

        var mf = m + s / 60.0;
        if (mf > 30.0) {
            mf = 60.0 - mf;
        }
        st.glow = mf <= 1.0 ? 1.0 - mf : 0.0;
        st.glowGB = (255.0 - 185.0 * st.glow).toNumber();

        for (var n = 1; n <= 12; n++) {
            var a = norm(n * 30.0 + st.dialA);
            var d = angDist(a, st.hourA);
            var base = (85.0 + 35.0 * Math.cos(Math.toRadians(d))).toNumber();
            var boost = 0.0;
            var drop = 0.0;
            if (d <= 60.0) {
                boost = 135.0 * (1.0 - d / 60.0);
                drop = 50.0 * (1.0 - d / 60.0);
            }
            var scale = 1.0 - d / 180.0 * 0.85;
            st.numAngle[n - 1] = a;
            st.numR[n - 1] = clamp((base + boost).toNumber(), 50, 255);
            st.numGB[n - 1] = clamp((base - drop).toNumber(), 50, 255);
            st.numScale[n - 1] = scale < 0.15 ? 0.15 : scale;
        }
        return st;
    }
}
