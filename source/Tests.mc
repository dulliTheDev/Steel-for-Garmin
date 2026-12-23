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
    for (var i = 0; i < 10; i++) {
        w.record(100 * i);
        if (i < 9 && !w.expire(100 * i + 90)) { return false; }
    }
    w.record(1100);
    return w.done() && w.untilTime == 0 && w.sets.size() == 10 && w.volume() == 7040000;
}

(:test)
function testSync(logger) {
    var w = new Workout(null);
    var message = {"v"=>1, "type"=>"plan", "id"=>"abc",
                   "plan"=>[["A",1,500,5,0],["B",1,20000,8,45]]};
    if (!w.receive(message)) { return false; }
    w.record(100);
    if (w.grams != 20000 || w.reps != 8 || w.receive(message)) { return false; }
    w.record(101);
    w = new Workout(w.snapshot());
    var ack = {"v"=>1, "type"=>"ack", "id"=>"abc", "seq"=>1};
    if (!w.receive(ack) || w.receive(ack) || w.outgoing()["seq"] != 2) { return false; }
    return w.receive({"v"=>1, "type"=>"ack", "id"=>"abc", "seq"=>2}) && !w.pending();
}

(:test)
function testInvalidPlan(logger) {
    var w = new Workout(null);
    return !w.receive({"v"=>1, "type"=>"plan", "id"=>"abc",
                       "plan"=>[["A",25,0,10,90]]}) && w.session == null;
}

(:test)
function testFreeTraining(logger) {
    var w = new SteelView().fresh();
    w.adjust(true,1);
    w.record(100);
    w.record(105);
    if (w.sets.size() != 1 || w.volume() != 25000 || !w.expire(190)) { return false; }
    w.record(200);
    return w.sets.size() == 2 && w.untilTime == 290;
}

(:test)
function testPageEditing(logger) {
    var p = new Pages(null,null,11);
    if (p.rows.size() != 0) { return false; }
    p.open(0,true);
    p.selectPage(0);
    p.change(1);
    p.selectPage(0);
    p.change(1);
    p.selectPage(0);
    if (p.rows.size() != 0 || p.selectPage(0) != 1) { return false; }
    if (p.rows[0].size() != 2 || p.rows[0][0] != 1) { return false; }
    p.open(1,true);
    p.selectPage(1);
    p.change(-1);
    p.selectPage(1);
    p.change(1);
    p.cancel();
    if (p.rows[0].size() != 2 || p.rows[0][0] != 1) { return false; }
    p.open(1,true);
    p.change(1);
    p.selectPage(1);
    return p.rows.size() == 1 && p.selectPage(1) == 0 && p.rows.size() == 0;
}

(:test)
function testPageMigration(logger) {
    var old = [[0,1,2],[4,2,1],[6,7,8]];
    var migrated = new Pages(null,old,11);
    var cleared = new Pages([],old,11);
    return migrated.rows.size() == 1 && migrated.rows[0][0] == 4 && cleared.rows.size() == 0;
}

(:test)
function testReorder(logger) {
    var p = new Pages([[1],[2],[3]],null,11);
    p.open(1,true);
    p.change(1);
    p.selectPage(1);
    p.change(-1);
    return p.selectPage(1) == 3 && p.rows[0][0] == 2 && p.rows[2][0] == 1;
}
