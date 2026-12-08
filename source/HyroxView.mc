import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.UserProfile;
import Toybox.WatchUi;

const C_RUN = 0x00E676;
const C_STATION = 0xFF9100;
const C_ROX = 0x40C4FF;
const C_GRAY = 0x9E9E9E;
const C_WHITE = 0xFFFFFF;

function fmtTime(ms as Number) as String {
    var s = ms / 1000;
    var h = s / 3600;
    var m = (s % 3600) / 60;
    var sec = s % 60;
    if (h > 0) {
        return h.format("%d") + ":" + m.format("%02d") + ":" + sec.format("%02d");
    }
    return m.format("%d") + ":" + sec.format("%02d");
}

function fmtPace(spd as Float) as String {
    if (spd < 0.8) { return "--:--"; }
    var secPerKm = (1000.0 / spd).toNumber();
    if (secPerKm > 1199) { return "--:--"; }
    return (secPerKm / 60).format("%d") + ":" + (secPerKm % 60).format("%02d");
}

function fmtHr(h as Number?) as String {
    if (h == null || h <= 0) { return "--"; }
    return h.format("%d");
}

class HyroxView extends WatchUi.View {
    hidden var m as RaceModel;
    hidden var zones as Array<Number>? = null;

    function initialize(model as RaceModel) {
        View.initialize();
        m = model;
        if (UserProfile has :getHeartRateZones) {
            zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_RUNNING);
        }
    }

    // Sykkeen väri Garminiin asetettujen juoksun sykealueiden mukaan.
    hidden function hrColor(h as Number?) as Number {
        var z = zones;
        if (h == null || z == null || z.size() < 6) { return C_WHITE; }
        if (h > z[4]) { return 0xFF1744; } // alue 5
        if (h > z[3]) { return 0xFF9100; } // alue 4
        if (h > z[2]) { return 0x00E676; } // alue 3
        if (h > z[1]) { return 0x40C4FF; } // alue 2
        return 0xBDBDBD;                    // alue 1
    }

    hidden function txt(dc as Graphics.Dc, x as Number, y as Number, font as Graphics.FontType, color as Number, s as String) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(0x000000, 0x000000);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        if (m.state == STATE_READY) {
            drawReady(dc, w, h);
        } else if (m.state == STATE_RACING) {
            drawRace(dc, w, h);
        } else {
            drawDone(dc, w, h);
        }
    }

    hidden function drawReady(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var cx = w / 2;
        txt(dc, cx, h * 18 / 100, Graphics.FONT_MEDIUM, 0xFFD600, "HYROX");
        txt(dc, cx, h * 33 / 100, Graphics.FONT_XTINY, C_GRAY, "SYKE");
        txt(dc, cx, h * 45 / 100, Graphics.FONT_NUMBER_MILD, hrColor(m.hr), fmtHr(m.hr));
        txt(dc, cx, h * 60 / 100, Graphics.FONT_TINY, C_WHITE, "Roxzone " + (m.useRox ? "ON" : "OFF") + " (MENU)");
        txt(dc, cx, h * 71 / 100, Graphics.FONT_TINY, C_WHITE, "Askel " + m.stepCm + " cm (UP/DOWN)");
        txt(dc, cx, h * 85 / 100, Graphics.FONT_SMALL, C_RUN, "START = aloita");
    }

    // Sykealueen numero (1-5) Garminiin asetettujen alueiden mukaan.
    hidden function hrZone(h as Number?) as Number {
        var z = zones;
        if (h == null || z == null || z.size() < 6) { return 0; }
        if (h > z[4]) { return 5; }
        if (h > z[3]) { return 4; }
        if (h > z[2]) { return 3; }
        if (h > z[1]) { return 2; }
        return 1;
    }

    // Garminin juoksunäytön tyyli: kolme kenttäriviä, harmaat erotinviivat,
    // pieni otsikko ja iso arvo. Osuuden tyyppi näkyy värillisenä kaarena reunalla.
    hidden function drawRace(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var now = System.getTimer();
        var cx = w / 2;
        var t = m.types[m.current];
        var col = (t == TYPE_RUN) ? C_RUN : ((t == TYPE_STATION) ? C_STATION : C_ROX);

        // Värikaari ylhäällä: vihreä = juoksu, oranssi = asema, sininen = roxzone
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(h * 3 / 100);
        dc.drawArc(cx, h / 2, w / 2 - 2, Graphics.ARC_COUNTER_CLOCKWISE, 50, 130);

        // Erotinviivat
        var y1 = h * 37 / 100;
        var y2 = h * 69 / 100;
        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(0, y1, w, y1);
        dc.drawLine(0, y2, w, y2);
        dc.drawLine(cx, y1, cx, y2);

        // Kenttä 1: osuus ja osuuden aika
        txt(dc, cx, h * 12 / 100, Graphics.FONT_XTINY, col, m.names[m.current].toUpper());
        txt(dc, cx, h * 25 / 100, Graphics.FONT_NUMBER_MEDIUM, C_WHITE, fmtTime(m.segElapsed(now)));

        // Kenttä 2 vasen: vauhti (asemalla aseman keskisyke)
        var lx = w * 27 / 100;
        var rx = w * 73 / 100;
        var labelY = h * 43 / 100;
        var valueY = h * 56 / 100;
        if (t == TYPE_STATION) {
            var avg = m.segAvgHr();
            txt(dc, lx, labelY, Graphics.FONT_XTINY, C_GRAY, "Ka syke");
            txt(dc, lx, valueY, Graphics.FONT_NUMBER_MILD, C_WHITE, fmtHr(avg));
        } else {
            txt(dc, lx, labelY, Graphics.FONT_XTINY, C_GRAY, "Vauhti");
            txt(dc, lx, valueY, Graphics.FONT_NUMBER_MILD, C_WHITE, fmtPace(m.speed));
        }

        // Kenttä 2 oikea: syke ja sykealue
        var zn = hrZone(m.hr);
        var hrLabel = zn > 0 ? "Syke Z" + zn : "Syke";
        txt(dc, rx, labelY, Graphics.FONT_XTINY, C_GRAY, hrLabel);
        txt(dc, rx, valueY, Graphics.FONT_NUMBER_MILD, hrColor(m.hr), fmtHr(m.hr));

        // Kenttä 3: kokonaisaika ja lisätieto
        txt(dc, cx, h * 77 / 100, Graphics.FONT_NUMBER_MILD, C_WHITE, fmtTime(m.totalElapsed(now)));
        var info = "";
        if (t == TYPE_RUN) {
            info = "ka " + fmtPace(m.segAvgSpeed(now)) + "  " + m.segDist.toNumber() + " m";
        } else {
            info = "> " + m.nextName();
        }
        txt(dc, cx, h * 89 / 100, Graphics.FONT_XTINY, C_GRAY, info);
    }

    hidden function drawDone(dc as Graphics.Dc, w as Number, h as Number) as Void {
        var cx = w / 2;
        var runT = 0;
        var stT = 0;
        var roxT = 0;
        var rows = [] as Array<String>;
        for (var i = 0; i < m.segTimes.size(); i++) {
            var st = m.segTimes[i];
            var ty = m.types[i];
            if (ty == TYPE_RUN) { runT += st; } else if (ty == TYPE_STATION) { stT += st; } else { roxT += st; }
            rows.add(m.names[i] + "  " + fmtTime(st));
        }
        var head = [
            "Juoksut  " + fmtTime(runT),
            "Asemat  " + fmtTime(stT)
        ] as Array<String>;
        if (m.useRox) { head.add("Roxzone  " + fmtTime(roxT)); }
        if (m.usedDeviceSpeed) {
            head.add("Vauhtikerroin " + m.calFactor.format("%.2f"));
        } else {
            head.add("Askel ~" + (m.stepCm * m.calFactor).toNumber() + " cm");
        }
        head.addAll(rows);
        rows = head;

        var visible = 5;
        var maxScroll = rows.size() - visible;
        if (maxScroll < 0) { maxScroll = 0; }
        if (m.scroll > maxScroll) { m.scroll = maxScroll; }
        if (m.scroll < 0) { m.scroll = 0; }

        txt(dc, cx, h * 13 / 100, Graphics.FONT_XTINY, C_RUN, "MAALI");
        txt(dc, cx, h * 25 / 100, Graphics.FONT_NUMBER_MILD, C_WHITE, fmtTime(m.totalMs));

        var y = h * 40 / 100;
        var step = h * 9 / 100;
        for (var j = 0; j < visible && m.scroll + j < rows.size(); j++) {
            txt(dc, cx, y + j * step, Graphics.FONT_XTINY, C_WHITE, rows[m.scroll + j]);
        }

        var foot = m.savedMsg.length() > 0 ? m.savedMsg + " - BACK sulkee" : "START = tallenna";
        txt(dc, cx, h * 89 / 100, Graphics.FONT_XTINY, 0xFFD600, foot);
    }
}
