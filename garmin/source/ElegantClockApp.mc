import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ElegantClockApp extends Application.AppBase {
    private var _view as ElegantClockView?;

    function initialize() {
        AppBase.initialize();
        Settings.load();
    }

    function getInitialView() {
        _view = new ElegantClockView();
        return [_view, new ElegantClockDelegate(_view)];
    }

    // Settings changed in Garmin Connect on the phone.
    function onSettingsChanged() as Void {
        Settings.load();
        WatchUi.requestUpdate();
    }

    // The same settings on the watch, where the watch offers them for a face.
    function getSettingsView() {
        return SettingsMenu.build();
    }
}
