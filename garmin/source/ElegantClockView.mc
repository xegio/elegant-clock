// Elegant Clock watch face: the 24-hour convergence dial, polished hands, and up to eight
// data fields you choose. Fields step aside when a hand crosses them, and fade in the
// minute either side of the hour so the convergence stays the star.
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// Layout as fractions of the radius, matching the Pebble face.
const NUMERAL_R = 0.82;
const FIELD_R = 0.47;

class ElegantClockView extends WatchUi.WatchFace {
    private var _cx as Number = 130;
    private var _cy as Number = 130;
    private var _r as Number = 128;
    private var _awake as Boolean = true;
    private var _quantize as Boolean = true;
    private var _numFonts as Array = [];        // tiers: small, medium, large, extra large
    private var _valueFont = null;
    private var _tinyFont = null;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        _cx = w / 2;
        _cy = h / 2;
        _r = (w < h ? w : h) / 2 - 2;
        _numFonts = [
            WatchUi.loadResource(Rez.Fonts.NumS),
            WatchUi.loadResource(Rez.Fonts.NumM),
            WatchUi.loadResource(Rez.Fonts.NumL),
            WatchUi.loadResource(Rez.Fonts.NumXL)
        ];
        _valueFont = WatchUi.loadResource(Rez.Fonts.Value);
        _tinyFont = WatchUi.loadResource(Rez.Fonts.Tiny);
        var ds = System.getDeviceSettings();
        // MIP screens show 64 colors (levels 0, 85, 170, 255). Round to them ourselves so
        // the spec's dim grays land on a visible level. AMOLED screens get exact colors.
        _quantize = !((ds has :requiresBurnInProtection) && ds.requiresBurnInProtection);
    }

    function onExitSleep() as Void {
        _awake = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        WatchUi.requestUpdate();
    }

    // ---------------------------------------------------------------------------------

    private function level(v as Number) as Number {
        if (!_quantize) {
            return v < 0 ? 0 : (v > 255 ? 255 : v);
        }
        var q = ((v + 42) / 85) * 85;
        return q < 0 ? 0 : (q > 255 ? 255 : q);
    }

    private function rgb(r as Number, g as Number, b as Number) as Number {
        return (level(r) << 16) | (level(g) << 8) | level(b);
    }

    // Point at radius r along angle a (degrees, 0 = 12 o'clock, clockwise), w px sideways
    // (positive w = the clockwise side).
    private function at(a as Float, r as Float, w as Float) as Array {
        var rad = Math.toRadians(a);
        var sn = Math.sin(rad);
        var cs = Math.cos(rad);
        return [_cx + sn * r + cs * w, _cy - cs * r + sn * w];
    }

    private function line(dc as Graphics.Dc, p as Array, q as Array, width as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        dc.drawLine(p[0], p[1], q[0], q[1]);
    }

    // A faceted blade: tip at len, widest (half-width w) at `shoulder` from the center,
    // a short point `tail` behind it. The counterclockwise facet is lit, the clockwise
    // facet shaded, so the hand reads as a ridge.
    private function blade(dc as Graphics.Dc, a as Float, len as Float, tail as Float, shoulder as Float,
                           w as Float, lit as Number, shade as Number) as Void {
        var tip = at(a, len, 0.0);
        var back = at(a, -tail, 0.0);
        dc.setColor(lit, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([back, at(a, shoulder, -w), tip]);
        dc.setColor(shade, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([back, at(a, shoulder, w), tip]);
    }

    private function slotAngle(i as Number) as Float {
        return i * 45.0;
    }

    // ---------------------------------------------------------------------------------

    function onUpdate(dc as Graphics.Dc) as Void {
        var t = System.getClockTime();
        var s = ClockMath.state(t.hour, t.min, t.sec);
        var showSeconds = _awake && Settings.secondHand == 1;
        var converging = t.min == 59 || t.min == 0;
        var R = _r.toFloat();
        var big = _r >= 125;

        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Bezel: a fine gray ring.
        dc.setColor(rgb(85, 85, 85), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(_cx, _cy, _r);

        // Hour bars ride the turning dial. The bar at the hour's numeral takes its color.
        for (var bi = 0; bi < 12; bi++) {
            var ba = s.dialA + 30.0 * bi;
            var bn = (bi + 11) % 12;        // bar bi sits on numeral bi (12 at bi = 0)
            var col = (s.numScale[bn] as Float) >= 0.9
                ? rgb(s.numR[bn] as Number, s.numGB[bn] as Number, s.numGB[bn] as Number)
                : rgb(170, 170, 170);
            line(dc, at(ba, R * 0.93, 0.0), at(ba, R * 0.975, 0.0), big ? 3 : 2, col);
        }

        // Numerals: size and color by distance from the hour hand; the hour's own numeral
        // gets a dark red halo.
        for (var n = 1; n <= 12; n++) {
            var sc = s.numScale[n - 1] as Float;
            var tier = sc >= 0.9 ? 3 : (sc >= 0.7 ? 2 : (sc >= 0.5 ? 1 : 0));
            var p = at(s.numAngle[n - 1] as Float, R * NUMERAL_R, 0.0);
            var font = _numFonts[tier];
            var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
            if (tier == 3) {
                dc.setColor(rgb(85, 0, 0), Graphics.COLOR_TRANSPARENT);
                for (var dx = -1; dx <= 1; dx++) {
                    for (var dy = -1; dy <= 1; dy++) {
                        if (dx != 0 || dy != 0) {
                            dc.drawText(p[0] + dx, p[1] + dy, font, n.toString(), just);
                        }
                    }
                }
            }
            dc.setColor(rgb(s.numR[n - 1] as Number, s.numGB[n - 1] as Number, s.numGB[n - 1] as Number),
                        Graphics.COLOR_TRANSPARENT);
            dc.drawText(p[0], p[1], font, n.toString(), just);
        }

        var shown = drawFields(dc, s, converging, R);

        // Hand colors: white with a gray shaded facet, warming to red near the hour.
        var g = s.glow;
        var gb = s.glowGB;
        var handLit = rgb(255, gb, gb);
        var handShade = rgb(170 + (85 * g).toNumber(), gb * 2 / 3, gb * 2 / 3);
        var arm = rgb(170 + (85 * g).toNumber(), 170 - (100 * g).toNumber(), 170 - (100 * g).toNumber());
        var red = rgb(255, 0, 0);
        var redShade = rgb(170, 0, 0);

        // Quarter arms (the hour hand's cross). An arm stops short of a field it would cut.
        for (var k = 1; k <= 3; k++) {
            var qa = ClockMath.norm(s.hourA + 90.0 * k);
            var outer = R * 0.72;
            for (var si = 0; si < Settings.SLOT_COUNT; si++) {
                if (shown[si] && ClockMath.angDist(qa, slotAngle(si)) < 18.0) {
                    outer = R * (FIELD_R - 0.13);
                }
            }
            line(dc, at(qa, big ? 9.0 : 8.0, 0.0), at(qa, outer, 0.0), 1, arm);
        }

        // Hour arm: a broad red blade. Minute hand: long and slim, with a short tail.
        var hw = big ? 6.0 : 5.0;
        blade(dc, s.hourA, R * 0.58, hw, R * 0.12, hw, red, redShade);
        blade(dc, s.minA, R * 0.78, R * 0.14, R * 0.10, big ? 4.0 : 3.5, handLit, handShade);

        // Second hand: a hairline with a round counterweight, only while awake.
        if (showSeconds) {
            line(dc, at(s.secA, -R * 0.18, 0.0), at(s.secA, R * 0.9, 0.0), 1, handLit);
            var cw = at(s.secA, -R * 0.14, 0.0);
            dc.setColor(handLit, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cw[0], cw[1], big ? 3 : 2);
        }

        // Center jewel, a glass bead: dark red ring, red disc, and a pink catch-light up
        // and to the left with a white glint inside it.
        var cap = big ? 7 : 6;
        dc.setColor(redShade, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, cap);
        dc.setColor(red, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx, _cy, cap - 2);
        dc.setColor(rgb(255, 170, 170), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx - 1.5, _cy - 1.5, 2);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(_cx - 2, _cy - 2, 1);
    }

    // Draws the chosen fields. Returns which spots are showing, so the quarter arms can
    // stop short of them.
    private function drawFields(dc as Graphics.Dc, s as FaceState, converging as Boolean, R as Float) as Array {
        var shown = new [Settings.SLOT_COUNT];
        var valueCol = Settings.fieldColor == 1 ? rgb(255, 255, 255)
            : (Settings.fieldColor == 2 ? rgb(255, 85, 85) : rgb(170, 170, 170));
        var iconCol = Settings.fieldColor == 2 ? rgb(170, 0, 0) : rgb(170, 170, 170);
        var faded = rgb(85, 85, 85);
        var iconS = R * 0.07;
        var valueH = dc.getFontHeight(_valueFont);
        // Glass tiles only when every field has room: no two neighboring spots in use.
        var glass = Settings.fieldStyle == 0;
        for (var ci = 0; ci < Settings.SLOT_COUNT; ci++) {
            if (Settings.slots[ci] != Fields.NONE && Settings.slots[(ci + 1) % Settings.SLOT_COUNT] != Fields.NONE) {
                glass = false;
            }
        }

        for (var i = 0; i < Settings.SLOT_COUNT; i++) {
            shown[i] = false;
            var kind = Settings.slots[i];
            if (kind == Fields.NONE) {
                continue;
            }
            var a = slotAngle(i);
            var nearHour = ClockMath.angDist(a, s.hourA);
            var nearHand = nearHour < ClockMath.angDist(a, s.minA) ? nearHour : ClockMath.angDist(a, s.minA);
            var crossed = nearHand < 26.0;
            if ((converging && nearHour < 35.0) || (crossed && Settings.dodge == 1)) {
                continue;     // hidden: the hands meet here, or you chose to hide
            }
            var fade = converging || crossed;
            shown[i] = true;

            var p = at(a, R * FIELD_R, 0.0);
            var x = (p[0] as Float).toNumber();
            var y = (p[1] as Float).toNumber();
            var data = Fields.read(kind);
            var iconY = y - (valueH / 2) - 2 - iconS.toNumber();
            var valueY = y + (iconS / 2).toNumber();
            if (glass) {
                var topW = (kind == Fields.DATE && data[1] != null)
                    ? dc.getTextWidthInPixels(data[1] as String, _tinyFont) : (2 * iconS).toNumber();
                var valueW = dc.getTextWidthInPixels(data[0] as String, _valueFont);
                tile(dc, x, iconY - iconS.toNumber(), valueY + valueH / 2, valueW > topW ? valueW : topW, R, fade);
            }
            if (kind == Fields.DATE) {
                dc.setColor(fade ? faded : iconCol, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, iconY, _tinyFont, data[1] != null ? data[1] : "",
                            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                Fields.drawIcon(dc, kind, x, iconY, iconS, fade ? faded : iconCol, data[1]);
            }
            dc.setColor(fade ? faded : valueCol, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, valueY, _valueFont, data[0] as String,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        return shown;
    }

    // A glass tile behind a field: a black body that hides what's behind, a fine rim, and
    // a short bright edge along the top left, like light catching glass.
    private function tile(dc as Graphics.Dc, x as Number, top as Number, bottom as Number,
                          contentW as Number, R as Float, fade as Boolean) as Void {
        var padX = (R * 0.06).toNumber();
        var padY = (R * 0.035).toNumber();
        var w = contentW + 2 * padX;
        var h = bottom - top + 2 * padY;
        var left = x - w / 2;
        var t = top - padY;
        var r = (R * 0.09).toNumber();
        if (r > h / 2) {
            r = h / 2;
        }
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(left, t, w, h, r);
        dc.setColor(rgb(85, 85, 85), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawRoundedRectangle(left, t, w, h, r);
        if (!fade) {
            dc.setColor(rgb(170, 170, 170), Graphics.COLOR_TRANSPARENT);
            dc.drawLine(left + r, t, left + (w * 0.55).toNumber(), t);
        }
    }

    // The field spot under a touch, as its field kind, or null.
    function fieldAt(x as Number, y as Number) as Number? {
        var R = _r.toFloat();
        for (var i = 0; i < Settings.SLOT_COUNT; i++) {
            if (Settings.slots[i] == Fields.NONE) {
                continue;
            }
            var p = at(slotAngle(i), R * FIELD_R, 0.0);
            var dx = x - (p[0] as Float);
            var dy = y - (p[1] as Float);
            if (dx * dx + dy * dy < (R * 0.18) * (R * 0.18)) {
                return Settings.slots[i];
            }
        }
        return null;
    }
}
