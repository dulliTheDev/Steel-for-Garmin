import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.System;
import Toybox.Communications;
import Toybox.Application;
import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class SteelApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }

    function getInitialView() {
        var view = new SteelView();
        return [view, new SteelInput(view)];
    }
}

class Transfer extends Communications.ConnectionListener {
    function initialize() { ConnectionListener.initialize(); }
    // Transport success alone cannot confirm a database write on iOS.
    function onComplete() {}
    function onError() {}
}

class SteelView extends WatchUi.View {
    var workout;
    var recording;
    var paused = false;
    var finished = false;
    var page = 0;
    var editing = -1;
    var choice = 0;
    var confirmDiscard = false;
    var warning = null;
    var pages;
    var labels = ["Trainingszeit","Puls","Kalorien","Puls Ø","Puls max.",
                  "Uhrzeit","Sätze","Volumen kg","Pause","Wdh.","Gewicht kg"];
    private var clock = new Timer.Timer();
    private var retry = new Timer.Timer();
    private var frozenRest = 0;
    private var duration = 0;
    private var result = "";
    private const GREEN = 0xBDFF55;
    private const MUTED = 0xA3B4C7;

    function fresh() {
        var w = new Workout(null);
        w.plan = [["Freies Training",100,0,10,90]];
        w.grams = 0;
        return w;
    }

    function initialize() {
        View.initialize();
        var saved = Storage.getValue("workout-v1");
        workout = saved == null ? fresh() : new Workout(saved);
        if (workout.done() && !workout.pending()) { workout = fresh(); }
        if (saved instanceof Toybox.Lang.Dictionary && saved["closed"] == true) {
            finished = workout.pending();
            result = "Sync offen";
            if (!finished) { workout = fresh(); }
        }
        workout.expire(Time.now().value());
        pages = new Pages(Storage.getValue("screens-v2"), Storage.getValue("screens-v1"), labels.size());
    }

    function save() {
        var state = workout.snapshot();
        state["closed"] = finished;
        Storage.setValue("workout-v1", state);
    }

    function sendNext() {
        retry.stop();
        if (!workout.pending()) { return; }
        retry.start(method(:sendNext), 30000, false);
        try {
            Communications.transmit(workout.outgoing(), null, new Transfer());
        } catch (e) {
            // Retry from persisted state.
        }
    }

    function onPhone(msg as Communications.PhoneAppMessage) as Void {
        if (finished && !workout.pending()) { return; }
        if (workout.receive(msg.data)) {
            save();
            if (finished && !workout.pending()) {
                Storage.deleteValue("workout-v1");
                if (result.equals("Sync offen")) { result = "Übertragen"; }
            }
            sendNext();
            WatchUi.requestUpdate();
        }
    }

    function onShow() {
        Communications.registerForPhoneAppMessages(method(:onPhone));
        sendNext();
        if (recording != null && !paused) { clock.start(method(:tick),1000,true); }
    }

    function onHide() { clock.stop(); retry.stop(); }

    function tick() {
        if (workout.expire(Time.now().value())) {
            save();
            if (Attention has :vibrate) {
                Attention.vibrate([new Attention.VibeProfile(80,400)]);
            }
        }
        WatchUi.requestUpdate();
    }

    function begin() {
        if (workout.done()) {
            if (workout.pending()) { sendNext(); warning = "Sync offen"; return; }
            workout = fresh();
        }
        try {
            if (recording == null) {
                recording = ActivityRecording.createSession({
                    :name=>"Steel", :sport=>Activity.SPORT_TRAINING,
                    :subSport=>Activity.SUB_SPORT_STRENGTH_TRAINING
                });
            }
            if (recording == null || (!recording.isRecording() && !recording.start())) {
                recording = null;
                warning = "Start fehlgeschlagen";
                return;
            }
        } catch (e) { recording = null; warning = "Start fehlgeschlagen"; return; }
        if (paused && frozenRest > 0) {
            workout.untilTime = Time.now().value() + frozenRest;
        }
        paused = false;
        clock.start(method(:tick),1000,true);
        save();
    }

    function pause() {
        duration = seconds(Activity.getActivityInfo().timerTime);
        if (!recording.stop()) { warning = "Stopp fehlgeschlagen"; return; }
        clock.stop();
        frozenRest = rest();
        paused = true;
        choice = workout.done() ? 1 : 0;
    }

    function finish(keep) {
        try {
            if (!(keep ? recording.save() : recording.discard())) {
                warning = "Bitte erneut versuchen";
                return;
            }
        } catch (e) { warning = "Bitte erneut versuchen"; return; }
        recording = null;
        paused = false;
        finished = true;
        result = keep ? "Gespeichert" : "Verworfen";
        if (!workout.pending()) { Storage.deleteValue("workout-v1"); }
        else { save(); }
    }

    function selectAction() {
        warning = null;
        if (!pages.mode.equals("closed")) {
            var selected = pages.selectPage(page);
            if (selected < 0) { editing = 0; }
            else { page = selected; }
            if (pages.dirty) {
                Storage.setValue("screens-v2", pages.rows);
                pages.dirty = false;
            }
        } else if (editing >= 0) {
            editing++;
            if (editing >= 2) { editing = -1; }
        } else if (finished) {
            if (workout.pending()) { sendNext(); return; }
            workout = fresh();
            finished = false;
            page = 0;
        } else if (paused) {
            if (choice == 0) { begin(); }
            else if (choice == 1) { finish(true); }
            else if (!confirmDiscard) { confirmDiscard = true; }
            else { confirmDiscard = false; finish(false); }
        } else if (recording == null) { begin(); }
        else { pause(); }
    }

    function backAction() {
        warning = null;
        if (!pages.mode.equals("closed")) { pages.cancel(); return true; }
        if (editing >= 0) { editing = -1; return true; }
        if (recording == null) { return false; }
        if (paused) {
            if (confirmDiscard) { confirmDiscard = false; }
            else { begin(); }
            return true;
        }
        if (workout.done()) { pause(); return true; }
        if (workout.untilTime != 0) {
            workout.untilTime = 0;
        } else {
            workout.record(Time.now().value());
            recording.addLap();
            sendNext();
        }
        save();
        page = 0;
        return true;
    }

    function change(delta) {
        warning = null;
        if (finished || confirmDiscard) { return; }
        if (paused) { choice = (choice+3+delta)%3; }
        else if (!pages.mode.equals("closed")) { pages.change(delta); }
        else if (editing < 0) {
            var n = pages.rows.size()+1;
            page = (page+n+delta)%n;
        } else {
            workout.adjust(editing == 0, -delta);
            save();
        }
    }

    function menu() {
        if (finished || paused || warning != null) { return; }
        if (editing >= 0) { editing = -1; return; }
        if (!pages.mode.equals("closed")) { pages.cancel(); return; }
        pages.open(page, !workout.done() && workout.untilTime == 0);
    }

    function drawEditor(dc) {
        var mode = pages.mode;
        var pos = pages.cursor;
        var tiny = Graphics.FONT_XTINY;
        var title = page == 0 ? "Datenseiten" : "Seite "+page;
        var value = "";
        var hint = "START: OK";
        if (mode.equals("menu")) {
            value = pages.options[pos];
            var n = pages.options.size();
            if (n > 1) {
                line(dc,270,tiny,MUTED,pages.options[(pos+1)%n]);
                if (n > 2) { line(dc,131,tiny,MUTED,pages.options[(pos+n-1)%n]); }
            }
        } else if (mode.equals("layout")) {
            title = "Layout";
            value = pos == 0 ? "1 Feld" : (pos+1)+" Felder";
            line(dc,269,tiny,MUTED,"UP / DOWN");
        } else if (mode.equals("field")) {
            title = "Feld "+(pages.slot+1)+" / "+pages.count;
            value = labels[pos];
            line(dc,270,tiny,MUTED,labels[(pos+1)%labels.size()]);
            line(dc,131,tiny,MUTED,labels[(pos+labels.size()-1)%labels.size()]);
            if (pages.slot+1 == pages.count) { hint = "Speichern: START"; }
        } else if (mode.equals("move")) {
            value = "Position "+(pos+1);
            hint = "START: OK";
        } else {
            value = "Löschen?";
            hint = "START: Ja";
            line(dc,270,tiny,MUTED,"BACK: Nein");
        }
        line(dc,70,tiny,MUTED,title);
        line(dc,200,Graphics.FONT_SMALL,GREEN,value);
        line(dc,329,tiny,Graphics.COLOR_WHITE,hint);
    }

    function rest() {
        var r = workout.untilTime - Time.now().value();
        return r > 0 ? r : 0;
    }

    function seconds(ms) { return ms == null ? 0 : ms / 1000; }
    function elapsed(t) {
        return (t / 60).toString() + ":" + (t % 60).format("%02d");
    }

    function kilos(g) {
        return (g / 1000).toString() + ((g % 1000 == 0) ? "" : ",5");
    }

    function metric(id, info) {
        var now = System.getClockTime();
        var data = [elapsed(seconds(info.timerTime)), info.currentHeartRate,
            info.calories, info.averageHeartRate, info.maxHeartRate,
            now.hour.format("%02d")+":"+now.min.format("%02d"), workout.sets.size(),
            kilos(workout.volume()), elapsed(rest()), workout.reps, kilos(workout.grams)];
        return data[id] == null ? "--" : data[id].toString();
    }
    private function line(dc, y, font, color, label) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (dc.getTextWidthInPixels(label, font) > 350) { font = Graphics.FONT_XTINY; }
        while (dc.getTextWidthInPixels(label, font) > 350 && label.length() > 3) {
            label = label.substring(0, label.length()-3) + "..";
        }
        dc.drawText(dc.getWidth()/2, y, font, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onUpdate(dc) {
        var tiny = Graphics.FONT_XTINY;
        var mid = Graphics.FONT_MEDIUM;
        var white = Graphics.COLOR_WHITE;
        dc.setColor(white,Graphics.COLOR_BLACK);
        dc.clear();
        if (warning != null) {
            line(dc,195,tiny,0xFF9966,warning);
            line(dc,260,tiny,white,"START: OK");
            return;
        }
        if (finished) {
            line(dc,85,Graphics.FONT_SMALL,GREEN,result);
            line(dc,156,mid,white,elapsed(duration));
            line(dc,222,tiny,white,workout.sets.size()+" Sätze");
            line(dc,268,tiny,white,kilos(workout.volume())+" kg");
            line(dc,330,tiny,GREEN,workout.pending() ? "Sync offen" : "START: Neu");
            return;
        }
        if (paused) {
            line(dc,69,tiny,MUTED,"STOPP  "+elapsed(duration));
            if (confirmDiscard) {
                line(dc,159,tiny,white,"Aktivität verwerfen?");
                line(dc,220,tiny,0xFF8866,"START: Verwerfen");
                line(dc,283,tiny,white,"BACK: Zurück");
            } else {
                var options = ["Fortsetzen","Speichern","Verwerfen"];
                for (var i=0; i<3; i++) {
                    line(dc,144+i*68,Graphics.FONT_SMALL,choice==i ? GREEN : MUTED,options[i]);
                }
                line(dc,343,tiny,white,"START: OK");
            }
            return;
        }
        if (!pages.mode.equals("closed")) { drawEditor(dc); return; }
        var size = pages.rows.size();
        if (size > 0) {
            for (var j=0; j<=size; j++) {
                dc.setColor(j==page ? GREEN : 0x455362,Graphics.COLOR_BLACK);
                dc.fillCircle(208-size*8+j*16,26,4);
            }
        }
        var info = Activity.getActivityInfo();
        if (page > 0) {
            var row = pages.rows[page-1];
            var n = row.size();
            for (var k=0; k<n; k++) {
                var id = row[k];
                var y = 208+(2*k-n+1)*(n == 2 ? 72 : 54);
                line(dc,y-28,tiny,MUTED,labels[id]);
                line(dc,y+22,n == 3 ? mid : Graphics.FONT_LARGE,white,metric(id,info));
            }
            return;
        }
        var active = recording != null;
        line(dc,66,tiny,GREEN,active ? elapsed(seconds(info.timerTime)) : "STEEL");
        if (workout.done()) {
            line(dc,151,Graphics.FONT_SMALL,white,"Plan beendet");
            line(dc,220,mid,white,kilos(workout.volume())+" kg");
            line(dc,294,tiny,GREEN,active ? "START: Stopp" : "START: Weiter");
        } else if (workout.untilTime != 0 && active) {
            line(dc,129,tiny,MUTED,"PAUSE");
            line(dc,200,Graphics.FONT_NUMBER_MILD,white,elapsed(rest()));
            line(dc,273,tiny,MUTED,workout.plan[workout.exercise()][0]);
            line(dc,328,tiny,GREEN,"LAP: Weiter");
        } else {
            line(dc,122,Graphics.FONT_SMALL,white,workout.plan[workout.exercise()][0]);
            line(dc,170,tiny,MUTED,"Satz "+(workout.sets.size()+1));
            line(dc,221,mid,editing==0 ? GREEN : white,kilos(workout.grams)+" kg");
            line(dc,276,Graphics.FONT_SMALL,editing==1 ? GREEN : white,workout.reps+" Wdh.");
            line(dc,333,tiny,GREEN,editing>=0 ? "START: OK" :
                (active ? "LAP: Satzende" : "START: Los"));
        }
    }
}

class SteelInput extends WatchUi.BehaviorDelegate {
    private var screen;
    function initialize(view) {
        BehaviorDelegate.initialize();
        screen = view;
    }

    function update() { WatchUi.requestUpdate(); return true; }
    function onSelect() {
        if (screen.warning != null) { screen.warning = null; }
        else { screen.selectAction(); }
        return update();
    }
    function onMenu() { screen.menu(); return update(); }
    function onBack() {
        if (screen.warning != null) { screen.warning = null; return update(); }
        if (!screen.backAction()) { return false; }
        return update();
    }
    function onPreviousPage() { screen.change(-1); return update(); }
    function onNextPage() { screen.change(1); return update(); }
}
