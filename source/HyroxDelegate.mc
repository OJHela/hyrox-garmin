import Toybox.Lang;
import Toybox.WatchUi;

// Napit Forerunner 265:ssä:
//   START/STOP  = aloita kisa / kisan aikana valikko (jatka, peru lap, lopeta)
//   BACK/LAP    = seuraava osuus (ainoa nappi jota kisassa tarvitaan)
//   UP / DOWN   = ennen starttia askelpituus, maalissa tulosten selaus
//   MENU (pitkä UP) = ennen starttia Roxzone päälle/pois
// Kosketusnäyttö on kisan aikana pois käytöstä, ettei hikinen käsi tee vahinkokierroksia.
class HyroxDelegate extends WatchUi.BehaviorDelegate {
    hidden var m as RaceModel;

    function initialize(model as RaceModel) {
        BehaviorDelegate.initialize();
        m = model;
    }

    function onSelect() as Boolean {
        if (m.state == STATE_READY) {
            m.start();
        } else if (m.state == STATE_RACING) {
            var menu = new WatchUi.Menu2({:title => "Kisa"});
            menu.addItem(new WatchUi.MenuItem("Jatka", null, :resume, null));
            menu.addItem(new WatchUi.MenuItem("Peru edell. LAP", null, :undo, null));
            menu.addItem(new WatchUi.MenuItem("Lopeta kisa", null, :stop, null));
            WatchUi.pushView(menu, new RaceMenuDelegate(m), WatchUi.SLIDE_UP);
        } else if (!m.handled) {
            pushFinishMenu();
        }
        return true;
    }

    function onBack() as Boolean {
        if (m.state == STATE_RACING) {
            m.lap();
            return true;
        }
        if (m.state == STATE_DONE && !m.handled) {
            pushFinishMenu();
            return true;
        }
        return false; // valmis-näytössä tai tallennuksen jälkeen: sulje sovellus
    }

    function onMenu() as Boolean {
        if (m.state == STATE_READY) { m.toggleRox(); }
        return true;
    }

    function onNextPage() as Boolean {
        if (m.state == STATE_READY) {
            m.changeStep(-1);
        } else if (m.state == STATE_DONE) {
            m.scroll += 1;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function onPreviousPage() as Boolean {
        if (m.state == STATE_READY) {
            m.changeStep(1);
        } else if (m.state == STATE_DONE) {
            m.scroll -= 1;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        return m.state == STATE_RACING;
    }

    function onSwipe(evt as WatchUi.SwipeEvent) as Boolean {
        return m.state == STATE_RACING;
    }

    hidden function pushFinishMenu() as Void {
        var menu = new WatchUi.Menu2({:title => "Maali"});
        menu.addItem(new WatchUi.MenuItem("Tallenna", null, :save, null));
        menu.addItem(new WatchUi.MenuItem("Hylkää", null, :discard, null));
        WatchUi.pushView(menu, new FinishMenuDelegate(m), WatchUi.SLIDE_UP);
    }
}

class RaceMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var m as RaceModel;

    function initialize(model as RaceModel) {
        Menu2InputDelegate.initialize();
        m = model;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :undo) {
            m.undoLap();
        } else if (id == :stop) {
            m.stopEarly();
        }
    }
}

class FinishMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var m as RaceModel;

    function initialize(model as RaceModel) {
        Menu2InputDelegate.initialize();
        m = model;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        if (id == :save) {
            m.save();
        } else if (id == :discard) {
            m.discard();
        }
    }
}
