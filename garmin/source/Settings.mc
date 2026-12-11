// The face's settings, read from the properties that Garmin Connect (on the phone) and
// the on-watch menu both write. Defaults live in resources/settings/properties.xml.
import Toybox.Application;
import Toybox.Lang;

module Settings {
    const SLOT_COUNT = 8;   // field spots, clockwise from the top, every 45 degrees

    var slots as Array<Number> = [9, 0, 2, 0, 3, 0, 1, 0];
    var dodge as Number = 0;        // 0 fade a field a hand crosses, 1 hide it
    var fieldColor as Number = 0;   // 0 soft gray, 1 white, 2 the hour's red
    var fieldStyle as Number = 0;   // 0 glass tiles (when fields have room), 1 plain
    var secondHand as Number = 1;   // 0 off, 1 while the watch is awake after a wrist turn

    function load() as Void {
        for (var i = 0; i < SLOT_COUNT; i++) {
            slots[i] = read("Slot" + i, slots[i]);
        }
        dodge = read("FieldDodge", dodge);
        fieldColor = read("FieldColor", fieldColor);
        fieldStyle = read("FieldStyle", fieldStyle);
        secondHand = read("SecondHand", secondHand);
    }

    function read(key as String, fallback as Number) as Number {
        var v = null;
        try {
            v = Application.Properties.getValue(key);
        } catch (e) {
            v = null;
        }
        return (v instanceof Number) ? v : fallback;
    }

    function write(key as String, value as Number) as Void {
        Application.Properties.setValue(key, value);
        load();
    }
}
