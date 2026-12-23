import Toybox.Lang;

class Workout {
    // Name, set count, grams, reps, seconds of rest after each set.
    var plan = [["Bankdrücken",4,80000,10,90], ["Rudern",3,60000,12,75],
                ["Kniebeugen",3,70000,8,90]];
    var session = null;
    var acknowledged = 0;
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
            if (saved.hasKey("plan")) {
                plan = saved["plan"];
                session = saved["session"];
                acknowledged = saved["ack"];
            } else {
                // Preserve the single-exercise workout from version 0.1.
                plan = [plan[0]];
            }
        }
    }

    function snapshot() {
        return {"sets"=>sets, "reps"=>reps, "grams"=>grams, "restUntil"=>untilTime,
                "plan"=>plan, "session"=>session, "ack"=>acknowledged};
    }

    function exercise() {
        var remaining = sets.size();
        for (var i = 0; i < plan.size(); i++) {
            if (remaining < plan[i][1]) { return i; }
            remaining -= plan[i][1];
        }
        return plan.size();
    }

    function done() { return exercise() == plan.size(); }

    function totalSets() {
        var n = 0;
        for (var i = 0; i < plan.size(); i++) { n += plan[i][1]; }
        return n;
    }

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
        var previous = exercise();
        var rest = plan[previous][4];
        sets.add({"grams"=>grams, "reps"=>reps, "completedAt"=>now});
        if (!done()) {
            if (rest > 0) { untilTime = now + rest; }
            if (exercise() != previous) {
                grams = plan[exercise()][2];
                reps = plan[exercise()][3];
            }
        }
    }

    function expire(now) {
        if (untilTime == 0 || now < untilTime) { return false; }
        untilTime = 0;
        return true;
    }

    function volume() {
        var total = 0l;
        for (var i = 0; i < sets.size(); i++) {
            var row = sets[i] as Dictionary;
            total += row["grams"] * row["reps"];
        }
        return total;
    }

    function pending() { return session != null && acknowledged < sets.size(); }

    function outgoing() {
        if (!pending()) { return null; }
        return {"v"=>1, "type"=>"set", "id"=>session, "seq"=>acknowledged+1,
                "set"=>sets[acknowledged], "total"=>totalSets()};
    }

    function receive(msg) {
        if (!(msg instanceof Dictionary) || msg["v"] != 1) { return false; }
        var id = msg["id"];
        if (!(id instanceof String) || id.length() < 1 || id.length() > 64) { return false; }
        if ("ack".equals(msg["type"])) {
            if (!pending() || !id.equals(session) || msg["seq"] != acknowledged+1) {
                return false;
            }
            acknowledged++;
            return true;
        }
        if (!"plan".equals(msg["type"]) || session != null || sets.size() != 0 ||
            !validPlan(msg["plan"])) { return false; }
        session = id;
        plan = msg["plan"];
        grams = plan[0][2];
        reps = plan[0][3];
        return true;
    }

    private function validPlan(rows) {
        if (!(rows instanceof Array) || rows.size() < 1 || rows.size() > 6) { return false; }
        var count = 0;
        for (var i = 0; i < rows.size(); i++) {
            var row = rows[i];
            if (!(row instanceof Array) || row.size() != 5) { return false; }
            var name = row[0];
            if (!(name instanceof String) || name.length() < 1 || name.length() > 16) {
                return false;
            }
            for (var j = 1; j < 5; j++) {
                if (!(row[j] instanceof Number)) { return false; }
            }
            if (row[1] < 1 || row[1] > 24 || row[2] < 0 || row[2] > 500000 ||
                row[2] % 500 != 0 || row[3] < 1 || row[3] > 99 ||
                row[4] < 0 || row[4] > 600) { return false; }
            count += row[1];
        }
        return count <= 24;
    }
}
