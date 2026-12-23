// Keeps unfinished edits separate from the pages used during a workout.
class Pages {
    var rows = [];
    var mode = "closed";
    var options = [];
    var cursor = 0;
    var target = 0;
    var slot = 0;
    var count = 0;
    var draft = [];
    var dirty = false;
    var fieldCount;

    function initialize(saved, legacy, metrics) {
        fieldCount = metrics;
        if (saved != null) {
            rows = saved;
        } else if (legacy != null) {
            // 0.3 stored all three rows when any one field was changed.
            for (var i = 0; i < legacy.size(); i++) {
                var old = legacy[i];
                if (old.size() == 3 && (old[0] != i*3 || old[1] != i*3+1 || old[2] != i*3+2)) {
                    rows.add(old);
                }
            }
        }
    }

    function open(index, canAdjust) {
        target = index;
        mode = "menu";
        cursor = 0;
        options = [];
        if (index > 0) {
            options.add("Bearbeiten");
            if (rows.size() > 1) { options.add("Verschieben"); }
            options.add("Löschen");
        }
        if (rows.size() < 10) { options.add("Neue Seite"); }
        if (index == 0 && canAdjust) { options.add("Satz ändern"); }
        if (options.size() == 0) { options.add("Seitenlimit"); }
    }

    function change(delta) {
        var n = options.size();
        if (mode.equals("layout")) { n = 3; }
        if (mode.equals("field")) { n = fieldCount; }
        if (mode.equals("move")) { n = rows.size(); }
        if (mode.equals("delete")) { return; }
        cursor = (cursor+n+delta)%n;
    }

    function cancel() { mode = "closed"; }

    function moveTo(position) {
        var next = [];
        var source = 0;
        for (var i=0; i<rows.size(); i++) {
            if (i == position) { next.add(rows[target-1]); }
            else {
                if (source == target-1) { source++; }
                next.add(rows[source]);
                source++;
            }
        }
        rows = next;
    }

    // Return the selected page, or -1 to edit weight and repetitions.
    function selectPage(current) {
        if (mode.equals("menu")) {
            var action = options[cursor];
            if (action.equals("Satz ändern")) { cancel(); return -1; }
            if (action.equals("Seitenlimit")) { cancel(); return current; }
            if (action.equals("Löschen")) { mode = "delete"; return current; }
            if (action.equals("Verschieben")) {
                mode = "move";
                cursor = target-1;
                return current;
            }
            if (action.equals("Neue Seite")) { target = rows.size()+1; }
            draft = [];
            if (target <= rows.size()) {
                var old = rows[target-1];
                for (var j=0; j<old.size(); j++) { draft.add(old[j]); }
            }
            cursor = draft.size() > 0 ? draft.size()-1 : 0;
            mode = "layout";
            return current;
        }
        if (mode.equals("layout")) {
            count = cursor+1;
            slot = 0;
            mode = "field";
            cursor = draft.size() > 0 ? draft[0] : 0;
            return current;
        }
        if (mode.equals("field")) {
            if (slot < draft.size()) { draft[slot] = cursor; }
            else { draft.add(cursor); }
            slot++;
            if (slot < count) {
                cursor = slot < draft.size() ? draft[slot] : slot;
                return current;
            }
            var row = [];
            for (var i=0; i<count; i++) { row.add(draft[i]); }
            if (target > rows.size()) { rows.add(row); }
            else { rows[target-1] = row; }
            current = target;
        } else if (mode.equals("delete")) {
            var kept = [];
            for (var k=0; k<rows.size(); k++) {
                if (k != target-1) { kept.add(rows[k]); }
            }
            rows = kept;
            current = target > rows.size() ? rows.size() : target;
        } else if (mode.equals("move")) {
            moveTo(cursor);
            current = cursor+1;
        } else { return current; }
        dirty = true;
        cancel();
        return current;
    }
}
