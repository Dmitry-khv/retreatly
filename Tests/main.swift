import Foundation
let start = Date(timeIntervalSince1970: 0)
let values = [0,5,10,15,20]
var cases = 0
for a in values { for b in values { for c in values { for mode in 0...3 {
    let p = Plan(minutes:[a,b,c], mode:mode)
    if p.total == 0 { assert(p.stages.isEmpty); continue }
    var run = Session(plan:p,anchor:start)
    assert(run.elapsed(start) == -10)
    run.skip(start)
    var t = 0
    for s in p.stages {
        assert(run.position(start)?.stage == s)
        let cues = Set((0..<p.length(s)).compactMap { p.cue(s,at:$0) })
        assert(cues.count == [0,1,p.length(s)/300+1,[3,5,8,10][p.length(s)/300-1]][mode])
        t += p.length(s)
        assert(run.position(start.addingTimeInterval(Double(p.length(s)-1)))?.remaining == 1)
        run.skip(start)
        assert(run.elapsed(start) == t)
    }
    assert(run.position(start) == nil)
    var live = Session(plan:p,anchor:start)
    live.toggle(start.addingTimeInterval(11))
    assert(live.elapsed(start.addingTimeInterval(500)) == 1)
    live.toggle(start.addingTimeInterval(500))
    assert(live.elapsed(start.addingTimeInterval(510)) == 11)
    assert(live.position(start.addingTimeInterval(5000)) == nil)
    cases += 1
}}}}
print("Passed",cases,"plans")

func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }
let standard = Session(plan:Plan(minutes:[20,15,10],mode:2),anchor:start)
assert(standard.plan.total == 2700)
assert(standard.position(at(9)) == nil)
assert(standard.position(at(10))?.remaining == 1200)
assert(standard.position(at(1210))?.stage == .inquiry)
assert(standard.position(at(1660))?.remaining == 450)
assert(standard.elapsed(at(5000)) == 2700)
var short = Session(plan:Plan(minutes:[5,0,10],mode:3),anchor:start)
short.toggle(at(3))
short.skip(at(4))
assert(short.paused && short.position(at(100))?.remaining == 300)
short.skip(at(101))
assert(short.paused && short.position(at(200))?.stage == .feelings)
short.skip(at(201))
assert(short.elapsed(at(201)) == 900)
let solo = Session(plan:Plan(minutes:[0,5,0],mode:1),anchor:start)
assert(solo.position(at(10))?.index == 0 && solo.position(at(10))?.stage == .inquiry)
print("Passed session boundary checks")
