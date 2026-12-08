import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HyroxApp extends Application.AppBase {
    hidden var model as RaceModel? = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
        var mm = model;
        if (mm != null) { mm.shutdown(); }
    }

    function getInitialView() {
        var mm = new RaceModel();
        model = mm;
        return [new HyroxView(mm), new HyroxDelegate(mm)];
    }
}
