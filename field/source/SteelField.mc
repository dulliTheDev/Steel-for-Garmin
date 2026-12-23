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

    function initialize() {
        DataField.initialize();
        Communications.registerForPhoneAppMessages(method(:receive));
    }

    function onTimerStart() as Void {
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
    }

    function receive(msg as Communications.PhoneAppMessage) as Void {
        var data = msg.data;
        if (!(data instanceof Dictionary) || data["v"] != 1 ||
            !"state".equals(data["type"])) { return; }
        var name = data["exercise"];
        if (!(name instanceof String) || name.length() < 1 || name.length() > 48) { return; }
        var keys = ["at","set","reps","grams","restUntil"];
        for (var i=0; i<keys.size(); i++) {
            if (!(data[keys[i]] instanceof Number)) { return; }
        }
        var now = Time.now().value();
        if (data["at"] < lastStamp || data["at"] < now-120 || data["at"] > now+15 ||
            data["set"] < 1 || data["set"] > 999 || data["reps"] < 1 || data["reps"] > 999 ||
            data["grams"] < 0 || data["grams"] > 999999 ||
            data["restUntil"] < 0 || data["restUntil"] > now+3600) { return; }
        lastStamp = data["at"];
        state = data;
    }

    function compute(info as Activity.Info) as Void {
        var ms = info.timerTime;
        elapsed = ms == null ? 0 : ms / 1000;
    }

    private function duration(t) {
        return (t/60).toString()+":"+(t%60).format("%02d");
    }

    private function line(dc,y,label,font) {
        var limit = dc.getWidth()*82/100;
        if (dc.getTextWidthInPixels(label,font) > limit) { font = Graphics.FONT_XTINY; }
        while (label.length()>1 && dc.getTextWidthInPixels(label,font)>limit) {
            label = label.substring(0,label.length()-1);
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
        var title = "STEEL";
        var value = duration(elapsed);
        var detail = "Warte auf iPhone";
        if (state != null && now-lastStamp <= 120) {
            title = state["exercise"];
            var rest = state["restUntil"]-now;
            var kg = (state["grams"]/1000.0).format("%.2f");
            value = rest > 0 ? duration(rest) : kg+" kg";
            detail = rest > 0 ? "Pause" : "Satz "+state["set"]+" / "+state["reps"]+" Wdh.";
        }
        if (h >= 150) {
            line(dc,h/4,title,Graphics.FONT_TINY);
            line(dc,h/2,value,h>240 ? Graphics.FONT_LARGE : Graphics.FONT_SMALL);
            line(dc,3*h/4,detail,Graphics.FONT_XTINY);
        } else if (h >= 84) {
            line(dc,h/3,title,Graphics.FONT_XTINY);
            line(dc,2*h/3,value,Graphics.FONT_TINY);
        } else {
            line(dc,h/2,value,Graphics.FONT_XTINY);
        }
    }
}
