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
    var weight = false;
    var confirmReset = false;
    private var clock = new Timer.Timer();

    function initialize() {
        View.initialize();
        workout = new Workout(Storage.getValue("workout-v1"));
        workout.expire(Time.now().value());
    }

    private var retry = new Timer.Timer();

    function sendNext() {
        retry.stop();
        if (!workout.pending()) { return; }
        retry.start(method(:sendNext), 30000, false);
        try {
            Communications.transmit(workout.outgoing(), null, new Transfer());
        } catch (e) {
            // The persisted record remains queued for the next attempt.
        }
    }

    function onPhone(msg as Communications.PhoneAppMessage) as Void {
        if (workout.receive(msg.data)) {
            save();
            sendNext();
            WatchUi.requestUpdate();
        }
    }

    function onShow() {
        Communications.registerForPhoneAppMessages(method(:onPhone));
        sendNext();
        if (workout.untilTime != 0) { startClock(); }
    }

    function startClock() { clock.start(method(:tick), 1000, true); }
    function onHide() { clock.stop(); retry.stop(); }

    function tick() {
        if (workout.expire(Time.now().value())) {
            clock.stop();
            save();
            if (Attention has :vibrate) {
                Attention.vibrate([new Attention.VibeProfile(80, 400)]);
            }
        }
        WatchUi.requestUpdate();
    }

    function save() {
        Storage.setValue("workout-v1", workout.snapshot());
    }

    function selectAction() {
        if (workout.done()) {
            if (workout.pending()) { sendNext(); return; }
            if (confirmReset) {
                workout = new Workout(null);
                confirmReset = false;
            } else {
                confirmReset = true;
            }
        } else if (workout.untilTime != 0) {
            clock.stop();
            workout.untilTime = 0;
        } else {
            workout.record(Time.now().value());
            weight = false;
            if (workout.untilTime != 0) { startClock(); }
        }
        save();
        sendNext();
        WatchUi.requestUpdate();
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

    private function kg(g) {
        return (g / 1000).toString() + ((g % 1000 == 0) ? "" : ",5") + " kg";
    }

    function onUpdate(dc) {
        var green = 0xBAFF46;
        var white = Graphics.COLOR_WHITE;
        var small = Graphics.FONT_XTINY;
        dc.setColor(white, Graphics.COLOR_BLACK);
        dc.clear();
        var count = workout.sets.size();
        var total = workout.totalSets();
        var title = workout.session == null ? "STEEL" : (workout.pending() ? "SYNC ..." : "IRON");
        line(dc, 52, small, green, title);
        dc.setColor(0x35404B, Graphics.COLOR_BLACK);
        dc.fillRectangle(100, 83, 216, 6);
        dc.setColor(green, Graphics.COLOR_BLACK);
        if (count > 0) { dc.fillRectangle(100, 83, 216 * count / total, 6); }
        if (workout.done()) {
            line(dc, 136, Graphics.FONT_SMALL, white, count + " Sätze fertig");
            line(dc, 205, Graphics.FONT_MEDIUM, green, kg(workout.volume()));
            line(dc, 270, small, white, confirmReset ? "Sätze ersetzen?" : "Gesamtvolumen");
            line(dc, 330, small, green, workout.pending() ? "START: Sync" : (confirmReset ? "START: Ja" : "START: Neu"));
        } else if (workout.untilTime != 0) {
            var t = workout.untilTime - Time.now().value();
            if (t < 0) { t = 0; }
            line(dc, 130, small, white, "PAUSE");
            line(dc, 200, Graphics.FONT_NUMBER_MILD, green,
                (t / 60).toString() + ":" + (t % 60).format("%02d"));
            line(dc, 269, small, white, "Danach Satz " + (count+1));
            line(dc, 328, small, green, "START: Weiter");
        } else {
            line(dc, 124, Graphics.FONT_SMALL, white, workout.plan[workout.exercise()][0]);
            line(dc, 170, small, 0xABBDCF, "Satz " + (count+1) + " / " + total);
            line(dc, 221, Graphics.FONT_MEDIUM, weight ? green : white, kg(workout.grams));
            line(dc, 278, Graphics.FONT_SMALL, weight ? white : green, workout.reps + " Wdh.");
            line(dc, 336, small, white, "START: Fertig");
        }
    }
}

class SteelInput extends WatchUi.BehaviorDelegate {
    private var screen;
    function initialize(view) {
        BehaviorDelegate.initialize();
        screen = view;
    }

    function onSelect() {
        screen.selectAction();
        return true;
    }

    function onMenu() {
        screen.weight = !screen.weight;
        WatchUi.requestUpdate();
        return true;
    }

    function onBack() {
        if (!screen.confirmReset) { return false; }
        screen.confirmReset = false;
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() { return change(1); }
    function onNextPage() { return change(-1); }

    private function change(delta) {
        screen.workout.adjust(screen.weight, delta);
        screen.save();
        WatchUi.requestUpdate();
        return true;
    }
}
