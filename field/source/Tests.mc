(:test)
function testWeight(logger) {
    var field = new SteelField();
    return field.weight(0).equals("0") && field.weight(82500).equals("82,5") &&
           field.weight(1250).equals("1,25") && field.weight(1005).equals("1,005");
}

(:test)
function testSnapshot(logger) {
    var field = new SteelField();
    var msg = {"v"=>1,"type"=>"state","exercise"=>"Rudern","at"=>1000,
               "set"=>3,"total"=>2,"reps"=>10,"grams"=>50000,"restUntil"=>0};
    field.accept(msg,1000);
    if (field.fresh(1000)) { return false; }
    msg["total"] = 4;
    field.accept(msg,1000);
    return field.fresh(1120) && !field.fresh(1121);
}
