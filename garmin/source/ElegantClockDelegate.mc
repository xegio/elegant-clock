// Touch on the face: touch and hold a field to open the watch's own page for that data
// (heart rate, Body Battery, weather and so on), where the watch has one. Watch faces
// only get touch-and-hold, not plain taps (WatchFaceDelegate.onPress, API 4.2).
import Toybox.Complications;
import Toybox.Lang;
import Toybox.WatchUi;

class ElegantClockDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as ElegantClockView;

    function initialize(view as ElegantClockView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(evt as WatchUi.ClickEvent) as Boolean {
        if (!(Toybox has :Complications)) {
            return false;
        }
        var xy = evt.getCoordinates();
        var kind = _view.fieldAt(xy[0], xy[1]);
        if (kind == null) {
            return false;
        }
        var type = Fields.complicationType(kind);
        if (type == null) {
            return false;
        }
        try {
            Complications.exitTo(new Complications.Id(type));
            return true;
        } catch (e) {
            return false;
        }
    }

    // The watch reports this when partial updates run over budget. The face does not use
    // partial updates, so there is nothing to turn off.
    function onPowerBudgetExceeded(info as WatchUi.WatchFacePowerInfo) as Void {
    }
}
