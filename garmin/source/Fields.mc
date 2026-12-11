// Data fields you can place on the face: what each one reads, how it shows, and its icon.
// The numbers match tools/make_settings.py (the phone settings list).
import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

module Fields {
    const NONE = 0;
    const HEART_RATE = 1;
    const STEPS = 2;
    const BATTERY = 3;
    const BODY_BATTERY = 4;
    const STRESS = 5;
    const CALORIES = 6;
    const FLOORS = 7;
    const INTENSITY = 8;
    const DATE = 9;
    const TEMPERATURE = 10;
    const SUN = 11;
    const ALTITUDE = 12;
    const NOTIFICATIONS = 13;
    const RECOVERY = 14;
    const PULSE_OX = 15;
    const RESPIRATION = 16;
    const SOLAR = 17;
    const DISTANCE = 18;
    const KIND_COUNT = 19;

    const WEEKDAYS = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];

    // The watch's own data source for a field (Toybox.Complications, API 4.2). Used to
    // read a field when the direct API has nothing, and to open the matching page when
    // you touch and hold the field.
    function complicationType(kind as Number) as Number? {
        if (!(Toybox has :Complications)) {
            return null;
        }
        if (kind == HEART_RATE) { return Complications.COMPLICATION_TYPE_HEART_RATE; }
        if (kind == STEPS) { return Complications.COMPLICATION_TYPE_STEPS; }
        if (kind == BATTERY) { return Complications.COMPLICATION_TYPE_BATTERY; }
        if (kind == BODY_BATTERY) { return Complications.COMPLICATION_TYPE_BODY_BATTERY; }
        if (kind == STRESS) { return Complications.COMPLICATION_TYPE_STRESS; }
        if (kind == CALORIES) { return Complications.COMPLICATION_TYPE_CALORIES; }
        if (kind == FLOORS) { return Complications.COMPLICATION_TYPE_FLOORS_CLIMBED; }
        if (kind == INTENSITY) { return Complications.COMPLICATION_TYPE_INTENSITY_MINUTES; }
        if (kind == DATE) { return Complications.COMPLICATION_TYPE_DATE; }
        if (kind == TEMPERATURE) { return Complications.COMPLICATION_TYPE_CURRENT_TEMPERATURE; }
        if (kind == SUN) { return Complications.COMPLICATION_TYPE_SUNRISE; }
        if (kind == ALTITUDE) { return Complications.COMPLICATION_TYPE_ALTITUDE; }
        if (kind == NOTIFICATIONS) { return Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT; }
        if (kind == RECOVERY) { return Complications.COMPLICATION_TYPE_RECOVERY_TIME; }
        if (kind == PULSE_OX) { return Complications.COMPLICATION_TYPE_PULSE_OX; }
        if (kind == RESPIRATION) { return Complications.COMPLICATION_TYPE_RESPIRATION_RATE; }
        if (kind == SOLAR) { return Complications.COMPLICATION_TYPE_SOLAR_INPUT; }
        return null;
    }

    function complicationValue(kind as Number) {
        var t = complicationType(kind);
        if (t == null) {
            return null;
        }
        try {
            return Complications.getComplication(new Complications.Id(t)).value;
        } catch (e) {
            return null;     // ComplicationNotFoundException: this watch doesn't have it
        }
    }

    function whole(v) as String? {
        if (v == null) {
            return null;
        }
        if (v instanceof String) {
            return v;
        }
        if (v instanceof Float || v instanceof Double) {
            return Math.round(v).toNumber().format("%d");
        }
        if (v instanceof Number || v instanceof Long) {
            return v.format("%d");
        }
        return null;
    }

    // 12345 -> "12.3k" so big counts fit the spot.
    function compact(v) as String? {
        if (v == null || !(v instanceof Number || v instanceof Float || v instanceof Long)) {
            return whole(v);
        }
        if (v >= 10000) {
            return (v / 1000.0).format("%.1f") + "k";
        }
        return whole(v);
    }

    function clock(m as Time.Moment) as String {
        var g = Gregorian.info(m, Time.FORMAT_SHORT);
        var h = g.hour as Number;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        return h.format("%d") + ":" + (g.min as Number).format("%02d");
    }

    function statute(units) as Boolean {
        return units == System.UNIT_STATUTE;
    }

    // Returns [text, extra]: extra is the battery level 0-100 for the battery icon, the
    // weekday for the date, null otherwise. Text is "--" when there is no reading.
    function read(kind as Number) as Array {
        // Locals are declared once here so no name is declared twice in the function.
        var text = null;
        var extra = null;
        var v = null;
        var act = null;
        var smp = null;
        var ds = System.getDeviceSettings();
        try {
            var info = ActivityMonitor.getInfo();
            if (kind == HEART_RATE) {
                act = Activity.getActivityInfo();
                if (act != null && act.currentHeartRate != null) {
                    v = act.currentHeartRate;
                } else {
                    smp = ActivityMonitor.getHeartRateHistory(1, true).next();
                    if (smp != null && smp.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                        v = smp.heartRate;
                    }
                }
                text = whole(v != null ? v : complicationValue(kind));
            } else if (kind == STEPS) {
                text = compact(info.steps);
            } else if (kind == BATTERY) {
                extra = Math.round(System.getSystemStats().battery).toNumber();
                text = extra.format("%d") + "%";
            } else if (kind == BODY_BATTERY) {
                v = complicationValue(kind);
                if (v == null && (SensorHistory has :getBodyBatteryHistory)) {
                    smp = SensorHistory.getBodyBatteryHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST}).next();
                    v = smp != null ? smp.data : null;
                }
                text = whole(v);
            } else if (kind == STRESS) {
                v = (info has :stressScore) ? info.stressScore : null;          // API 5.0, 0-100
                if (v == null) {
                    v = complicationValue(kind);
                }
                if (v == null && (SensorHistory has :getStressHistory)) {
                    smp = SensorHistory.getStressHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST}).next();
                    v = smp != null ? smp.data : null;
                }
                text = whole(v);
            } else if (kind == CALORIES) {
                text = compact(info.calories);
            } else if (kind == FLOORS) {
                text = whole(info.floorsClimbed);
            } else if (kind == INTENSITY) {
                text = info.activeMinutesWeek != null ? whole(info.activeMinutesWeek.total) : null;
            } else if (kind == DATE) {
                var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
                text = (g.day as Number).format("%d");
                extra = WEEKDAYS[(g.day_of_week as Number) - 1];
            } else if (kind == TEMPERATURE) {
                act = Weather.getCurrentConditions();
                if (act != null && act.temperature != null) {
                    v = act.temperature.toFloat();                              // Celsius
                    if (statute(ds.temperatureUnits)) {
                        v = v * 9.0 / 5.0 + 32.0;
                    }
                    text = whole(v) + "°";
                }
            } else if (kind == SUN) {
                text = nextSunEvent();
            } else if (kind == ALTITUDE) {
                act = Activity.getActivityInfo();
                if (act != null && act.altitude != null) {
                    v = act.altitude.toFloat();                                 // meters
                    if (statute(ds.elevationUnits)) {
                        v = v * 3.28084;
                    }
                    text = compact(Math.round(v).toNumber());
                } else {
                    text = whole(complicationValue(kind));
                }
            } else if (kind == NOTIFICATIONS) {
                text = whole(ds.notificationCount);
            } else if (kind == RECOVERY) {
                v = (info has :timeToRecovery) ? info.timeToRecovery : null;    // hours
                text = v != null ? whole(v) + "h" : whole(complicationValue(kind));
            } else if (kind == PULSE_OX) {
                v = complicationValue(kind);
                if (v == null && (SensorHistory has :getOxygenSaturationHistory)) {
                    smp = SensorHistory.getOxygenSaturationHistory({:period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST}).next();
                    v = smp != null ? smp.data : null;
                }
                text = v != null ? whole(v) + "%" : null;
            } else if (kind == RESPIRATION) {
                v = (info has :respirationRate) ? info.respirationRate : null;  // breaths/min
                text = whole(v != null ? v : complicationValue(kind));
            } else if (kind == SOLAR) {
                act = System.getSystemStats();
                if ((act has :solarIntensity) && act.solarIntensity != null) {
                    text = whole(act.solarIntensity) + "%";
                }
            } else if (kind == DISTANCE) {
                if (info.distance != null) {
                    v = info.distance / 100000.0;                               // cm to km
                    if (statute(ds.distanceUnits)) {
                        v = v / 1.609344;
                    }
                    text = v.format("%.1f");
                }
            }
        } catch (e) {
            text = null;
        }
        return [text == null ? "--" : text, extra];
    }

    // The next sunrise or sunset, as a clock time.
    function nextSunEvent() as String? {
        if (!(Weather has :getSunrise)) {
            return null;
        }
        // Where: the weather's observation spot, else the watch's last known position.
        // Both need the Positioning permission (manifest.xml).
        var where = null;
        var c = Weather.getCurrentConditions();
        if (c != null) {
            where = c.observationLocationPosition;
        }
        if (where == null) {
            var a = Activity.getActivityInfo();
            where = a != null ? a.currentLocation : null;
        }
        if (where == null) {
            return null;
        }
        var now = Time.now();
        var rise = Weather.getSunrise(where, now);
        var set = Weather.getSunset(where, now);
        if (rise != null && now.value() < rise.value()) {
            return clock(rise);
        }
        if (set != null && now.value() < set.value()) {
            return clock(set);
        }
        var tomorrow = Weather.getSunrise(where, now.add(new Time.Duration(86400)));
        return tomorrow != null ? clock(tomorrow) : null;
    }

    // ------------------------------------------------------------------------------
    // Icons, drawn as small shapes in a box from -1 to 1 around (x, y), s px per unit.

    function shape(dc as Graphics.Dc, x as Number, y as Number, s as Float, pts as Array) as Void {
        var out = new [pts.size()];
        for (var i = 0; i < pts.size(); i++) {
            var p = pts[i] as Array;
            out[i] = [x + (p[0] as Float) * s, y + (p[1] as Float) * s];
        }
        dc.fillPolygon(out);
    }

    function stroke(dc as Graphics.Dc, x as Number, y as Number, s as Float, pts as Array) as Void {
        for (var i = 0; i + 1 < pts.size(); i++) {
            var a = pts[i] as Array;
            var b = pts[i + 1] as Array;
            dc.drawLine(x + (a[0] as Float) * s, y + (a[1] as Float) * s,
                        x + (b[0] as Float) * s, y + (b[1] as Float) * s);
        }
    }

    function drawIcon(dc as Graphics.Dc, kind as Number, x as Number, y as Number, s as Float,
                      color as Number, extra) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(s >= 7.0 ? 2 : 1);
        if (kind == HEART_RATE) {
            dc.fillCircle(x - 0.45 * s, y - 0.3 * s, 0.52 * s);
            dc.fillCircle(x + 0.45 * s, y - 0.3 * s, 0.52 * s);
            shape(dc, x, y, s, [[-0.96, -0.12], [0.96, -0.12], [0.0, 0.95]]);
        } else if (kind == STEPS) {
            dc.fillEllipse(x - 0.45 * s, y - 0.38 * s, 0.3 * s, 0.45 * s);
            dc.fillEllipse(x - 0.45 * s, y + 0.38 * s, 0.24 * s, 0.22 * s);
            dc.fillEllipse(x + 0.45 * s, y - 0.12 * s, 0.3 * s, 0.45 * s);
            dc.fillEllipse(x + 0.45 * s, y + 0.64 * s, 0.24 * s, 0.22 * s);
        } else if (kind == BATTERY || kind == BODY_BATTERY) {
            dc.setPenWidth(1);
            dc.drawRoundedRectangle(x - 0.95 * s, y - 0.5 * s, 1.75 * s, 1.0 * s, 0.2 * s);
            dc.fillRectangle(x + 0.8 * s, y - 0.22 * s, 0.18 * s, 0.44 * s);
            if (kind == BODY_BATTERY) {
                shape(dc, x, y, s, [[0.1, -0.42], [-0.35, 0.08], [-0.02, 0.08], [-0.12, 0.42], [0.33, -0.08], [0.0, -0.08]]);
            } else {
                var level = (extra instanceof Number) ? extra : 0;
                var w = (1.55 * s * (level < 0 ? 0 : (level > 100 ? 100 : level)) / 100.0);
                if (w >= 1.0) {
                    dc.fillRectangle(x - 0.85 * s, y - 0.38 * s, w, 0.76 * s);
                }
            }
        } else if (kind == STRESS) {
            stroke(dc, x, y, s, [[-1.0, 0.2], [-0.55, -0.55], [-0.1, 0.55], [0.35, -0.55], [0.75, 0.25], [1.0, 0.0]]);
        } else if (kind == CALORIES) {
            shape(dc, x, y, s, [[0.0, -1.0], [0.3, -0.45], [0.55, -0.75], [0.72, 0.0], [0.6, 0.6], [0.3, 0.95],
                                [-0.3, 0.95], [-0.6, 0.6], [-0.66, 0.05], [-0.35, -0.4]]);
        } else if (kind == FLOORS) {
            shape(dc, x, y, s, [[-1.0, 0.9], [-1.0, 0.35], [-0.35, 0.35], [-0.35, -0.25], [0.3, -0.25],
                                [0.3, -0.85], [1.0, -0.85], [1.0, 0.9]]);
        } else if (kind == INTENSITY) {
            shape(dc, x, y, s, [[0.25, -1.0], [-0.6, 0.15], [-0.05, 0.15], [-0.25, 1.0], [0.6, -0.2], [0.05, -0.2]]);
        } else if (kind == TEMPERATURE) {
            dc.fillRoundedRectangle(x - 0.2 * s, y - 1.0 * s, 0.4 * s, 1.4 * s, 0.2 * s);
            dc.fillCircle(x, y + 0.55 * s, 0.42 * s);
        } else if (kind == SUN || kind == SOLAR) {
            dc.fillCircle(x, y, 0.42 * s);
            for (var k = 0; k < 8; k++) {
                var a = Math.toRadians(k * 45.0);
                dc.drawLine(x + Math.sin(a) * 0.65 * s, y - Math.cos(a) * 0.65 * s,
                            x + Math.sin(a) * 0.98 * s, y - Math.cos(a) * 0.98 * s);
            }
        } else if (kind == ALTITUDE) {
            shape(dc, x, y, s, [[-1.0, 0.8], [-0.25, -0.8], [0.5, 0.8]]);
            shape(dc, x, y, s, [[0.1, 0.8], [0.55, -0.15], [1.0, 0.8]]);
        } else if (kind == NOTIFICATIONS) {
            dc.setPenWidth(1);
            dc.drawRectangle(x - 0.95 * s, y - 0.62 * s, 1.9 * s, 1.24 * s);
            stroke(dc, x, y, s, [[-0.95, -0.62], [0.0, 0.15], [0.95, -0.62]]);
        } else if (kind == RECOVERY) {
            shape(dc, x, y, s, [[-0.7, -1.0], [0.7, -1.0], [0.0, 0.0]]);
            shape(dc, x, y, s, [[-0.7, 1.0], [0.7, 1.0], [0.0, 0.0]]);
        } else if (kind == PULSE_OX) {
            dc.fillCircle(x, y + 0.35 * s, 0.6 * s);
            shape(dc, x, y, s, [[-0.56, 0.2], [0.56, 0.2], [0.0, -1.0]]);
        } else if (kind == RESPIRATION) {
            stroke(dc, x, y, s, [[-1.0, -0.55], [0.55, -0.55]]);
            stroke(dc, x, y, s, [[-1.0, 0.0], [1.0, 0.0]]);
            stroke(dc, x, y, s, [[-1.0, 0.55], [0.35, 0.55]]);
        } else if (kind == DISTANCE) {
            stroke(dc, x, y, s, [[-0.6, 1.0], [-0.6, -1.0]]);
            shape(dc, x, y, s, [[-0.6, -1.0], [0.9, -0.55], [-0.6, -0.1]]);
        }
    }
}
