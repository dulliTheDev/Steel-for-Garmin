(:test)
function testResume(logger) {
    var w = new Workout(null);
    w.adjust(true, 1);
    w.record(100);
    w = new Workout(w.snapshot());
    w.record(104);
    return w.sets.size() == 1 && w.volume() == 825000 &&
        !w.expire(189) && w.expire(190) && !w.expire(191);
}

(:test)
function testFinish(logger) {
    var w = new Workout(null);
    for (var i = 0; i < 4; i++) {
        w.record(100 * i);
        if (i < 3 && !w.expire(100 * i + 90)) { return false; }
    }
    w.record(500);
    return w.done() && w.untilTime == 0 && w.sets.size() == 4 && w.volume() == 3200000;
}
