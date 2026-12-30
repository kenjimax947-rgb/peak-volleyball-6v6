extends SceneTree
## Seeded, full-physics serve contacts for each side and each rotation.
## Start a fresh rally at each whistle. Never move a runner after lineup.
const Rally=preload("res://rally.gd")
const Air=preload("res://air.gd")
var g:=Rally.new()
var failures:=0
var sample:=10
var totals:={}
func _initialize()->void:call_deferred("run")
func expect(ok:bool,label:String)->void:
    if not ok:
        failures+=1
        if failures<14:print("FAIL ",label)
func count(d:Dictionary,label:String)->void:
    d[label]=d.get(label,0)+1
    totals[label]=totals.get(label,0)+1
func run()->void:
    if OS.get_cmdline_user_args().size()>0:sample=int(OS.get_cmdline_user_args()[0])
    root.add_child(g)
    g.setup_world(false,527003)
    g.begin(9,"match",1,true)
    g.goal=5000
    for r in 6:
        var record:={}
        var closest:=10.
        var duo:=[]
        for receive_team in 2:
            for i in sample:
                g.serving_side=1-receive_team
                g.rotations[receive_team]=r
                g.rotations[g.serving_side]=i%6
                g.lineup()
                var start:={}
                var setter=g.athletes[receive_team*6+1]
                for p in g.cpu.players(g,receive_team):
                    start[p.uid]=p.position
                    var route:Vector3=g.reception.route(p.uid%6,p.zone)
                    if p.uid%6 in [0,3] and p.zone in [2,3,4]:
                        expect(Air.horizontal(route*p.side-p.position).length()<4.3,"outside has an attainable release")
                g.events.clear()
                g.toss()
                var resolved:=false
                var assigned:=-1
                var contact:=false
                var crowd:=false
                var runners:Array=g.cpu.players(g,receive_team)
                for tick in 520:
                    await physics_frame
                    if g.phase=="toss":
                        for p in g.cpu.players(g,receive_team):
                            expect(Air.horizontal(start[p.uid]-p.position).length()<.02,"no early shift")
                    if not contact and g.phase=="live":
                        contact=true
                        assigned=g.cpu.receiver
                        if assigned>=0:
                            var passer=g.athletes[assigned]
                            if g.reception.passes(passer):count(record,"primary")
                            else:count(record,"emergency")
                            expect(passer.team==receive_team,"correct team")
                        if setter.uid!=assigned and g.cpu.support.has(setter.uid):
                            expect(g.cpu.support[setter.uid].z*setter.side<2.01,"setter releases")
                        for p in g.cpu.players(g,receive_team):
                            if p.zone not in [1,5,6] or not g.reception.passes(p) or p.uid==assigned or not g.cpu.support.has(p.uid):continue
                            expect(Air.horizontal(g.cpu.support[p.uid]-start[p.uid]).length()<1.18,"off-ball passer stays")
                    if g.phase=="dead":
                        count(record,"no return")
                        resolved=true
                        break
                    if contact:
                        for j in 6:
                            for k in j:
                                var separation:=Air.horizontal(runners[j].position-runners[k].position).length()
                                if separation<closest:
                                    closest=separation
                                    duo=[runners[j].zone,runners[k].zone,g.athletes[assigned].zone if assigned>=0 else -1]
                                if separation<.48 and not crowd:
                                    count(record,"crowd")
                                    crowd=true
                    if g.touch_total>=2:
                        var receiver=g.athletes[g.last_touch]
                        var job:=str(g.Roster.job(receiver.member_id))
                        count(record,job)
                        if g.last_kind in ["dig","dive"]:count(record,"clean")
                        else:count(record,g.last_kind)
                        resolved=true
                        break
                expect(resolved,"serve completed")
                g.events.clear()
        print("S in ",g.reception.zone_of(1,r)," ",record," minimum ",snappedf(closest,.01)," zones+receiver ",duo)
    var attempts:=sample*12
    print("Receiving ",attempts," serves ",totals)
    expect(int(totals.get("primary",0))>=attempts*.80,"real 3-passer coverage")
    expect(int(totals.get("clean",0))>=attempts*.7,"in-play receives")
    print("Failures: ",failures)
    quit(1 if failures else 0)
