import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Application;
import Toybox.Attention;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

enum {
    TYPE_RUN,
    TYPE_STATION,
    TYPE_ROX
}

enum {
    STATE_READY,
    STATE_RACING,
    STATE_DONE
}

// Kisan tila, ajanotto, tallennus ja vauhtilaskenta.
class RaceModel {
    // Asetukset
    var useRox as Boolean = true;
    var stepCm as Number = 110;
    var runDistance as Float = 1000.0;
    var paceSource as Number = 0; // 0 = auto (kellon nopeus, muuten kadenssi), 1 = aina kadenssi

    // Osuudet
    var names as Array<String> = [] as Array<String>;
    var types as Array<Number> = [] as Array<Number>;
    var segTimes as Array<Number> = [] as Array<Number>;
    var current as Number = 0;
    var state as Number = STATE_READY;

    // Ajat (System.getTimer, ms)
    var raceStart as Number = 0;
    var segStart as Number = 0;
    var totalMs as Number = 0;
    hidden var lastLapAt as Number = 0;
    hidden var lastTick as Number = 0;

    // Mittaukset
    var hr as Number? = null;
    var speed as Float = 0.0;      // tasoitettu nopeus m/s
    var calFactor as Float = 1.0;  // kalibrointikerroin, päivittyy jokaisen juoksun jälkeen
    hidden var prevCalFactor as Float = 1.0;
    var usedDeviceSpeed as Boolean = false;
    var segDist as Float = 0.0;    // arvioitu matka tällä osuudella (m)
    hidden var segHrSum as Number = 0;
    hidden var segHrCount as Number = 0;

    // Lopetus
    var handled as Boolean = false;
    var savedMsg as String = "";
    var scroll as Number = 0;

    hidden var session as ActivityRecording.Session? = null;

    // Omat FIT-kentät (näkyvät Garmin Connectissa, kun sovellus on asennettu Connect IQ Storesta)
    hidden var fRunNo as FitContributor.Field? = null;
    hidden var fStationNo as FitContributor.Field? = null;
    hidden var fLapDist as FitContributor.Field? = null;
    hidden var fSpeed as FitContributor.Field? = null;
    hidden var fRunTotal as FitContributor.Field? = null;
    hidden var fStationTotal as FitContributor.Field? = null;
    hidden var fRoxTotal as FitContributor.Field? = null;
    hidden var fStep as FitContributor.Field? = null;
    hidden var timer as Timer.Timer? = null;

    function initialize() {
        readSettings();
        buildSegments();
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
        lastTick = System.getTimer();
        var t = new Timer.Timer();
        t.start(method(:onTick), 1000, true);
        timer = t;
    }

    function readSettings() as Void {
        var v = Application.Properties.getValue("roxzone");
        if (v instanceof Boolean) { useRox = v; }
        v = Application.Properties.getValue("stepLengthCm");
        if (v instanceof Number) { stepCm = v; }
        v = Application.Properties.getValue("runDistance");
        if (v instanceof Number) { runDistance = v.toFloat(); }
        v = Application.Properties.getValue("paceSource");
        if (v instanceof Number) { paceSource = v; }
    }

    function buildSegments() as Void {
        var stations = ["SkiErg", "Sled Push", "Sled Pull", "Burpee BJ",
                        "Rowing", "Farmers", "Lunges", "Wall Balls"] as Array<String>;
        names = [] as Array<String>;
        types = [] as Array<Number>;
        for (var i = 0; i < 8; i++) {
            names.add("Run " + (i + 1) + "/8");
            types.add(TYPE_RUN);
            if (useRox) { names.add("Roxzone"); types.add(TYPE_ROX); }
            names.add(stations[i]);
            types.add(TYPE_STATION);
            if (useRox && i < 7) { names.add("Roxzone"); types.add(TYPE_ROX); }
        }
    }

    // ---- Asetukset kellosta (vain ennen starttia) ----

    function toggleRox() as Void {
        if (state != STATE_READY) { return; }
        useRox = !useRox;
        Application.Properties.setValue("roxzone", useRox);
        buildSegments();
        WatchUi.requestUpdate();
    }

    function changeStep(delta as Number) as Void {
        if (state != STATE_READY) { return; }
        stepCm += delta;
        if (stepCm < 50) { stepCm = 50; }
        if (stepCm > 200) { stepCm = 200; }
        Application.Properties.setValue("stepLengthCm", stepCm);
        WatchUi.requestUpdate();
    }

    // ---- Sekunnin välein ----

    function onTick() as Void {
        var now = System.getTimer();
        var dt = (now - lastTick) / 1000.0;
        lastTick = now;
        if (dt <= 0.0 || dt > 5.0) { dt = 1.0; }

        var h = null as Number?;
        var cad = null as Number?;
        var dev = null as Float?;
        var info = Activity.getActivityInfo();
        if (info != null) {
            h = info.currentHeartRate;
            cad = info.currentCadence;
            dev = info.currentSpeed;
        }
        if (h == null) {
            h = Sensor.getInfo().heartRate;
        }
        hr = h;

        // Vauhti: kellon oma nopeus (ranteen kiihtyvyysanturi / foot pod) tai kadenssi x askelpituus.
        // Halli-kisassa GPS ei toimi, joten GPS:ää ei käytetä lainkaan.
        var raw = 0.0;
        var fromDevice = false;
        if (paceSource == 0 && dev != null && dev > 0.3) {
            raw = dev;
            fromDevice = true;
        } else if (cad != null && cad > 50) {
            raw = cad / 60.0 * stepCm / 100.0;
        }
        raw = raw * calFactor;

        if (raw <= 0.0) {
            speed = speed * 0.5;
            if (speed < 0.3) { speed = 0.0; }
        } else if (speed <= 0.0) {
            speed = raw;
        } else {
            speed = speed * 0.6 + raw * 0.4;
        }

        if (state == STATE_RACING) {
            var fs = fSpeed;
            if (fs != null) { fs.setData(speed * 3.6); }
            segDist += raw * dt;
            if (fromDevice) { usedDeviceSpeed = true; }
            if (h != null && h > 0) {
                segHrSum += h;
                segHrCount += 1;
            }
        }
        WatchUi.requestUpdate();
    }

    // ---- Kisa ----

    function start() as Void {
        if (state != STATE_READY) { return; }
        var s = ActivityRecording.createSession({
            :name => "HYROX",
            :sport => Activity.SPORT_RUNNING,
            :subSport => Activity.SUB_SPORT_INDOOR_RUNNING // jos kääntäjä valittaa: Activity.SUB_SPORT_TREADMILL
        });
        createFitFields(s);
        s.start();
        session = s;
        var now = System.getTimer();
        raceStart = now;
        lastLapAt = now;
        current = 0;
        segTimes = [] as Array<Number>;
        resetSegment(now);
        state = STATE_RACING;
        buzz(1);
        WatchUi.requestUpdate();
    }

    // LAP-nappi: osuus vaihtuu. Viimeisellä osuudella (Wall Balls) LAP = maali.
    function lap() as Void {
        if (state != STATE_RACING) { return; }
        var now = System.getTimer();
        if (now - lastLapAt < 3000) { return; } // tuplapainallussuoja
        lastLapAt = now;
        segTimes.add(now - segStart);
        prevCalFactor = calFactor;
        if (types[current] == TYPE_RUN) { calibrate(); }

        if (current >= names.size() - 1) {
            finish(now);
            return;
        }
        var s = session;
        if (s != null) {
            writeLapFields();
            s.addLap();
        }
        current += 1;
        resetSegment(now);
        buzz(types[current] == TYPE_STATION ? 2 : 1);
        WatchUi.requestUpdate();
    }

    // Peru vahinkopainallus: palataan edelliselle osuudelle (kellon FIT-tiedostoon kierros jää).
    function undoLap() as Void {
        if (state != STATE_RACING || current == 0) { return; }
        var n = segTimes.size();
        var prev = segTimes[n - 1];
        segTimes = segTimes.slice(0, n - 1);
        current -= 1;
        segStart -= prev;
        calFactor = prevCalFactor;
        WatchUi.requestUpdate();
    }

    function stopEarly() as Void {
        if (state != STATE_RACING) { return; }
        var now = System.getTimer();
        segTimes.add(now - segStart);
        finish(now);
    }

    hidden function finish(now as Number) as Void {
        totalMs = now - raceStart;
        var s = session;
        if (s != null && s.isRecording()) {
            writeLapFields();
            writeSessionFields();
            s.stop();
        }
        state = STATE_DONE;
        scroll = 0;
        buzz(3);
        WatchUi.requestUpdate();
    }

    function save() as Void {
        var s = session;
        if (s != null) { s.save(); }
        session = null;
        handled = true;
        savedMsg = "Tallennettu";
        WatchUi.requestUpdate();
    }

    function discard() as Void {
        var s = session;
        if (s != null) { s.discard(); }
        session = null;
        handled = true;
        savedMsg = "Hylätty";
        WatchUi.requestUpdate();
    }

    // Sovellus suljetaan: älä hukkaa kisaa, tallenna.
    function shutdown() as Void {
        var t = timer;
        if (t != null) { t.stop(); }
        var s = session;
        if (s != null) {
            if (s.isRecording()) { s.stop(); }
            s.save();
            session = null;
        }
    }

    // ---- FIT-kentät ----

    hidden function createFitFields(s as ActivityRecording.Session) as Void {
        var lap = {:mesgType => FitContributor.MESG_TYPE_LAP};
        var ses = FitContributor.MESG_TYPE_SESSION;
        fRunNo = s.createField("juoksu_nro", 0, FitContributor.DATA_TYPE_UINT8, lap);
        fStationNo = s.createField("asema_nro", 1, FitContributor.DATA_TYPE_UINT8, lap);
        fLapDist = s.createField("arv_matka", 2, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => FitContributor.MESG_TYPE_LAP, :units => "m"});
        fSpeed = s.createField("arv_nopeus", 3, FitContributor.DATA_TYPE_FLOAT,
            {:mesgType => FitContributor.MESG_TYPE_RECORD, :units => "km/h"});
        fRunTotal = s.createField("juoksut_yht", 4, FitContributor.DATA_TYPE_FLOAT,
            {:mesgType => ses, :units => "min"});
        fStationTotal = s.createField("asemat_yht", 5, FitContributor.DATA_TYPE_FLOAT,
            {:mesgType => ses, :units => "min"});
        fRoxTotal = s.createField("roxzone_yht", 6, FitContributor.DATA_TYPE_FLOAT,
            {:mesgType => ses, :units => "min"});
        fStep = s.createField("askelpituus", 7, FitContributor.DATA_TYPE_UINT16,
            {:mesgType => ses, :units => "cm"});
    }

    // Monesko juoksu / asema nykyinen osuus on (1-8), muuten 0.
    hidden function ordinal(kind as Number) as Number {
        if (types[current] != kind) { return 0; }
        var n = 0;
        for (var i = 0; i <= current; i++) {
            if (types[i] == kind) { n += 1; }
        }
        return n;
    }

    hidden function writeLapFields() as Void {
        var f = fRunNo;
        if (f != null) { f.setData(ordinal(TYPE_RUN)); }
        f = fStationNo;
        if (f != null) { f.setData(ordinal(TYPE_STATION)); }
        f = fLapDist;
        if (f != null) { f.setData(types[current] == TYPE_STATION ? 0 : segDist.toNumber()); }
    }

    hidden function writeSessionFields() as Void {
        var run = 0;
        var st = 0;
        var rox = 0;
        for (var i = 0; i < segTimes.size(); i++) {
            if (types[i] == TYPE_RUN) { run += segTimes[i]; }
            else if (types[i] == TYPE_STATION) { st += segTimes[i]; }
            else { rox += segTimes[i]; }
        }
        var f = fRunTotal;
        if (f != null) { f.setData(run / 60000.0); }
        f = fStationTotal;
        if (f != null) { f.setData(st / 60000.0); }
        f = fRoxTotal;
        if (f != null) { f.setData(rox / 60000.0); }
        f = fStep;
        if (f != null) { f.setData((stepCm * calFactor).toNumber()); }
    }

    // ---- Apurit ----

    hidden function resetSegment(now as Number) as Void {
        segStart = now;
        segDist = 0.0;
        segHrSum = 0;
        segHrCount = 0;
    }

    // Juoksuosuus on tunnettu matka (oletus 1000 m) -> korjataan vauhtiarviota seuraavaa juoksua varten.
    hidden function calibrate() as Void {
        if (segDist < 300.0) { return; }
        var ratio = runDistance / segDist;
        if (ratio < 0.75) { ratio = 0.75; }
        if (ratio > 1.33) { ratio = 1.33; }
        calFactor = calFactor * ratio;
        if (calFactor < 0.5) { calFactor = 0.5; }
        if (calFactor > 2.0) { calFactor = 2.0; }
    }

    function segElapsed(now as Number) as Number {
        return state == STATE_RACING ? now - segStart : 0;
    }

    function totalElapsed(now as Number) as Number {
        if (state == STATE_RACING) { return now - raceStart; }
        if (state == STATE_DONE) { return totalMs; }
        return 0;
    }

    function segAvgHr() as Number? {
        if (segHrCount == 0) { return null; }
        return segHrSum / segHrCount;
    }

    function segAvgSpeed(now as Number) as Float {
        var ms = segElapsed(now);
        if (ms < 5000) { return 0.0; }
        return segDist / (ms / 1000.0);
    }

    function nextName() as String {
        if (current + 1 < names.size()) { return names[current + 1]; }
        return "MAALI";
    }

    hidden function buzz(count as Number) as Void {
        if (!(Attention has :vibrate)) { return; }
        var seq = [] as Array<Attention.VibeProfile>;
        for (var i = 0; i < count; i++) {
            seq.add(new Attention.VibeProfile(100, 300));
            seq.add(new Attention.VibeProfile(0, 150));
        }
        Attention.vibrate(seq);
    }
}
