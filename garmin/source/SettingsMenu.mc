// On-watch settings: pick a field for each spot, how fields step aside, the field color,
// the field style and the second hand. Garmin Connect on the phone shows the same settings.
import Toybox.Lang;
import Toybox.WatchUi;

module SettingsMenu {

    function slotNames() as Array {
        return [Rez.Strings.Slot0Title, Rez.Strings.Slot1Title, Rez.Strings.Slot2Title, Rez.Strings.Slot3Title,
                Rez.Strings.Slot4Title, Rez.Strings.Slot5Title, Rez.Strings.Slot6Title, Rez.Strings.Slot7Title];
    }

    // In field-number order (see Fields.mc).
    function fieldNames() as Array {
        return [Rez.Strings.FieldNone, Rez.Strings.FieldHeartRate, Rez.Strings.FieldSteps, Rez.Strings.FieldBattery,
                Rez.Strings.FieldBodyBattery, Rez.Strings.FieldStress, Rez.Strings.FieldCalories, Rez.Strings.FieldFloors,
                Rez.Strings.FieldIntensity, Rez.Strings.FieldDate, Rez.Strings.FieldTemperature, Rez.Strings.FieldSun,
                Rez.Strings.FieldAltitude, Rez.Strings.FieldNotifications, Rez.Strings.FieldRecovery,
                Rez.Strings.FieldPulseOx, Rez.Strings.FieldRespiration, Rez.Strings.FieldSolar, Rez.Strings.FieldDistance];
    }

    function optionNames(id as Symbol) as Array {
        if (id == :dodge) {
            return [Rez.Strings.DodgeFade, Rez.Strings.DodgeHide];
        }
        if (id == :color) {
            return [Rez.Strings.ColorGray, Rez.Strings.ColorWhite, Rez.Strings.ColorRed];
        }
        if (id == :style) {
            return [Rez.Strings.StyleGlass, Rez.Strings.StylePlain];
        }
        return [Rez.Strings.SecondsOff, Rez.Strings.SecondsWake];
    }

    function optionKey(id as Symbol) as String {
        if (id == :dodge) {
            return "FieldDodge";
        }
        if (id == :color) {
            return "FieldColor";
        }
        if (id == :style) {
            return "FieldStyle";
        }
        return "SecondHand";
    }

    function optionValue(id as Symbol) as Number {
        if (id == :dodge) {
            return Settings.dodge;
        }
        if (id == :color) {
            return Settings.fieldColor;
        }
        if (id == :style) {
            return Settings.fieldStyle;
        }
        return Settings.secondHand;
    }

    function text(id) as String {
        return WatchUi.loadResource(id) as String;
    }

    function build() as Array {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.SettingsTitle});
        var slots = slotNames();
        var fields = fieldNames();
        for (var i = 0; i < Settings.SLOT_COUNT; i++) {
            menu.addItem(new WatchUi.MenuItem(slots[i], text(fields[Settings.slots[i]]), i, null));
        }
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.DodgeTitle, text(optionNames(:dodge)[Settings.dodge]), :dodge, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.ColorTitle, text(optionNames(:color)[Settings.fieldColor]), :color, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.StyleTitle, text(optionNames(:style)[Settings.fieldStyle]), :style, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SecondsTitle, text(optionNames(:seconds)[Settings.secondHand]), :seconds, null));
        return [menu, new SettingsMenuDelegate()];
    }
}

// The top menu: a spot opens the list of fields; an option opens its choices.
class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var pick = new WatchUi.Menu2({:title => item.getLabel()});
        var names = (id instanceof Number) ? SettingsMenu.fieldNames() : SettingsMenu.optionNames(id as Symbol);
        var current = (id instanceof Number) ? Settings.slots[id] : SettingsMenu.optionValue(id as Symbol);
        for (var i = 0; i < names.size(); i++) {
            pick.addItem(new WatchUi.MenuItem(names[i], null, i, null));
        }
        pick.setFocus(current);
        WatchUi.pushView(pick, new SettingsPickDelegate(item), WatchUi.SLIDE_LEFT);
    }
}

// A list of choices for one spot or option. Picking one saves it and goes back.
class SettingsPickDelegate extends WatchUi.Menu2InputDelegate {
    private var _parent as WatchUi.MenuItem;

    function initialize(parent as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = _parent.getId();
        var value = item.getId() as Number;
        if (id instanceof Number) {
            Settings.write("Slot" + id, value);
        } else {
            Settings.write(SettingsMenu.optionKey(id as Symbol), value);
        }
        _parent.setSubLabel(item.getLabel());
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
