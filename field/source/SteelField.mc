import Toybox.Activity;
import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

class SteelFieldApp extends Application.AppBase {
    function initialize() { AppBase.initialize(); }
    function getInitialView() { return [new SteelField()]; }
}

class RequestStatus extends Communications.ConnectionListener {
    function initialize() { ConnectionListener.initialize(); }
    function onComplete() as Void {}
    function onError() as Void {}
}

// Steel iOS owns the set state. Garmin alone records the activity.
class SteelField extends WatchUi.DataField {
    private var state = null;
    private var lastStamp = 0;
    private var elapsed = 0;
    private var pulse = null;
    private var nextRequest = 0;

    function initialize() {
        DataField.initialize();
        Communications.registerForPhoneAppMessages(method(:receive));
    }

    function onTimerStart() as Void {
        requestState(Time.now().value());
    }

    private function requestState(now) {
        if (now < nextRequest) { return; }
        nextRequest = now+60;
        try {
            Communications.transmit({"v"=>1,"type"=>"getState"},null,new RequestStatus());
        } catch (e) {
            // The field can still receive a later snapshot from the phone.
        }
    }

    function onTimerReset() as Void {
        state = null;
        lastStamp = Time.now().value();
        elapsed = 0;
        pulse = null;
        nextRequest = 0;
    }

    function receive(msg as Communications.PhoneAppMessage) as Void {
        accept(msg.data,Time.now().value());
    }

    function accept(data,now) {
        if (!(data instanceof Dictionary) || data["v"] != 1 ||
            !"state".equals(data["type"])) { return; }
        var name = data["exercise"];
        if (!(name instanceof String) || name.length() < 1 || name.length() > 48) { return; }
        var keys = ["at","set","reps","grams","restUntil"];
        for (var i=0; i<keys.size(); i++) {
            if (!(data[keys[i]] instanceof Number)) { return; }
        }
        var total = data["total"];
        if (total != null && (!(total instanceof Number) || total < data["set"] || total > 999)) { return; }
        if (data["at"] <= lastStamp || data["at"] < now-120 || data["at"] > now+15 ||
            data["set"] < 1 || data["set"] > 999 || data["reps"] < 1 || data["reps"] > 999 ||
            data["grams"] < 0 || data["grams"] > 999999 ||
            data["restUntil"] < 0 || data["restUntil"] > now+3600) { return; }
        lastStamp = data["at"];
        state = data;
    }

    function compute(info as Activity.Info) as Void {
        var now = Time.now().value();
        if (info.timerState == Activity.TIMER_STATE_ON && !fresh(now)) { requestState(now); }
        pulse = info.currentHeartRate;
        var ms = info.timerTime;
        elapsed = ms == null ? 0 : ms / 1000;
    }

    function fresh(now) {
        return state != null && now-lastStamp <= 120 && now-lastStamp >= -15;
    }

    function weight(g) {
        var whole = (g/1000).toString();
        if (g%1000 == 0) { return whole; }
        var fraction = (g%1000).format("%03d");
        var digits = g%100 == 0 ? 1 : (g%10 == 0 ? 2 : 3);
        return whole+","+fraction.substring(0,digits);
    }

    private function duration(t) {
        return (t/60).toString()+":"+(t%60).format("%02d");
    }

    private function line(dc,y,label,font) {
        var limit = dc.getWidth()*82/100;
        if (dc.getTextWidthInPixels(label,font) > limit) { font = Graphics.FONT_XTINY; }
        if (dc.getTextWidthInPixels(label,font) > limit) {
            // Never display a clipped number as a different training target.
            label = "--";
        }
        dc.drawText(dc.getWidth()/2,y,font,label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var bg = getBackgroundColor();
        dc.setColor(bg == Graphics.COLOR_BLACK ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK,bg);
        dc.clear();
        var now = Time.now().value();
        var h = dc.getHeight();
        var title = "Trainingszeit";
        var value = duration(elapsed);
        var detail = pulse == null ? "Puls --" : pulse.toString()+" bpm";
        var status = state == null ? "STEEL" : "STEEL  /  Offline";
        if (fresh(now)) {
            title = state["exercise"];
            var rest = state["restUntil"]-now;
            var setLabel = "Satz "+state["set"];
            if (state["total"] != null) { setLabel += "/"+state["total"]; }
            status = rest > 0 ? "PAUSE" : setLabel;
            value = rest > 0 ? duration(rest) : weight(state["grams"])+" kg";
            detail = rest > 0 ? setLabel : state["reps"]+" Wdh.";
            if (h < 260 && rest <= 0) { detail = setLabel+"  "+detail; }
            if (h < 260 && rest > 0) { title = "Pause"; }
        }
        var small = Graphics.FONT_XTINY;
        var limit = dc.getWidth()*82/100;
        while (title.length()>2 && dc.getTextWidthInPixels(title,small)>limit) {
            title = title.substring(0,title.length()-2)+"…";
        }
        if (h >= 260) {
            line(dc,h*17/100,status,small);
            line(dc,h*36/100,title,Graphics.FONT_SMALL);
            line(dc,h*56/100,value,Graphics.FONT_LARGE);
            line(dc,h*76/100,detail,Graphics.FONT_SMALL);
        } else if (h >= 150) {
            line(dc,h/4,title,Graphics.FONT_TINY);
            line(dc,h/2,value,Graphics.FONT_SMALL);
            line(dc,3*h/4,detail,small);
        } else if (h >= 84) {
            line(dc,h/3,title,small);
            line(dc,2*h/3,value,Graphics.FONT_TINY);
        } else {
            line(dc,h/2,value,small);
        }
    }
}
