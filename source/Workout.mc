import Toybox.Lang;
class Workout {
    var sets = [];
    var reps = 10;
    var grams = 80000;
    var untilTime = 0;

    function initialize(saved) {
        if (saved instanceof Dictionary) {
            sets = saved["sets"];
            reps = saved["reps"];
            grams = saved["grams"];
            untilTime = saved["restUntil"];
        }
    }

    function snapshot() {
        return {"sets"=>sets, "reps"=>reps, "grams"=>grams, "restUntil"=>untilTime};
    }

    function done() { return sets.size() >= 4; }

    function adjust(weight, delta) {
        if (done() || untilTime != 0) { return; }
        if (weight) {
            var next = grams + 2500 * delta;
            if (next >= 0 && next <= 500000) { grams = next; }
        } else if (reps + delta >= 1 && reps + delta <= 99) {
            reps += delta;
        }
    }

    function record(now) {
        if (done() || untilTime != 0) { return; }
        sets.add({"grams"=>grams, "reps"=>reps, "completedAt"=>now});
        if (!done()) { untilTime = now + 90; }
    }

    function expire(now) {
        if (untilTime == 0 || now < untilTime) { return false; }
        untilTime = 0;
        return true;
    }

    function volume() {
        var total = 0;
        for (var i = 0; i < sets.size(); i++) {
            var row = sets[i] as Dictionary;
            total += row["grams"] * row["reps"];
        }
        return total;
    }
}
