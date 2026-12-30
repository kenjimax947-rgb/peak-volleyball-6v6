extends SceneTree
## Production formation, service changes, reserves and occupied online seats.
const Game=preload("res://rally.gd")
const Court=preload("res://net/court.gd")
var failures:=0
var checked:=0
func _initialize()->void:call_deferred("run")
func expect(ok:bool,label:String)->void:
    checked+=1
    if not ok:
        failures+=1
        if failures<30:print("FAIL ",label)

func inspect(g,team:int)->void:
    var row:Array=[null]
    var ids:={}
    var l:=0
    var passers:=[]
    var on_serve:bool=g.serving_side==team
    for zone in range(1,7):
        var p=g.zone_player(team,zone)
        var local:Vector3=p.position*p.side
        row.append(local)
        expect(not ids.has(p.member_id),"no duplicate player")
        ids[p.member_id]=true
        var slot:int=(zone-1+int(g.rotations[team]))%6
        expect(p.uid==slot+team*6,"fixed order")
        var cover:bool=(slot==2 or slot==5) and (zone>=5 or zone==1 and not on_serve) and (team==1 or not g.libero_rest)
        if cover:l+=1
        expect(p.member_id==(12+team if cover else g.roster.starters[p.uid]),"correct returning player r%d z%d"%[g.rotations[team],zone])
        if not on_serve:
            expect(absf(local.x)<4.34 and local.z>.24 and local.z<8.87,"inside court")
            if g.reception.passes(p):
                passers.append(local.x)
                expect(local.z>4.72,"receiver covers depth")
                expect(p.shirt_id in [0,3,6,9,12,13] or g.libero_rest,"two outsides + libero")
        if zone==1 and on_serve:
            expect(g.server==p.uid and p.serve_hold and local.z>9. and p.shirt_id not in [12,13],"actual server")
    expect(l<=1 and ids.size()==6,"unique six")
    if not on_serve:
        passers.sort()
        expect(passers.size()==3 and passers[0]<-2.5 and absf(passers[1])<.65 and passers[2]>2.5,"three receive lanes")
        expect(row[4].x<row[3].x and row[3].x<row[2].x and row[5].x<row[6].x and row[6].x<row[1].x,"lateral order")
        for pair in [[4,5],[3,6],[2,1]]:
            expect(row[pair[0]].z<row[pair[1]].z,"depth order")
        for a in range(1,7):
            for b in range(1,a):expect(row[a].distance_to(row[b])>.95,"nonoverlapping formation")

func run()->void:
    var g:=Game.new()
    root.add_child(g)
    g.setup_world(false,66418)
    for reserve in [false,true]:
        for slot in 6:g.roster.select(g.Roster.number(slot+14 if reserve else slot))
        g.roster.set_opponent(63 if reserve else 0)
        for n in [9,3,5,6,14,18]:
            g.begin(n)
            for side in 2:
                for r in 6:
                    g.rotations=[r,5-r]
                    g.serving_side=side
                    for rest in [false,true]:
                        g.libero_rest=rest
                        g.lineup()
                        inspect(g,0)
                        inspect(g,1)
                        var slot:int=(2 if r in [2,3,4] else 5) if n==18 else g.Roster.slot(n)
                        expect(g.active==slot and g.human.human and g.jersey==g.human.number(),"input follows selected slot")
                        expect(g.athletes.filter(func(p):return p.human).size()==1,"one controller")
    for home in [true,false]:
        var team:=0 if home else 1
        for slot in [2,5]:
            g.begin(18)
            g.goal=25
            g.rotations[team]=slot
            g.serving_side=team
            g.lineup()
            var starter:int=g.roster.starters[slot+team*6]
            for i in 3:
                expect(g.athletes[g.server].member_id==starter,"middle keeps service on winning streak")
                g.toss()
                g.point(team,"fixture")
                expect(g.reception.changes(g,team).is_empty(),"no change on retained service")
                g.lineup()
            g.toss()
            g.point(1-team,"fixture")
            expect(g.athletes[g.server].member_id==starter,"do not rewrite point/replay")
            var next:Array=g.reception.changes(g,team)
            expect(next.size()==1 and next[0].zone==1 and next[0].from==starter and next[0].to==12+team,"incoming replacement announced")
            var saved:Array=g.score.duplicate()
            g.score[1-team]=25
            expect(g.reception.changes(g,team).is_empty(),"no next-ball banner after match point")
            g.score=saved
            g.lineup()
            expect(g.zone_player(team,1).member_id==12+team and g.rotations[team]==slot,"immediate replacement after loss")
            for z in [6,5,4]:
                g.toss()
                g.point(team,"fixture")
                next=g.reception.changes(g,team)
                expect((next.size()==1 and next[0].to==starter and next[0].zone==4) if z==4 else next.is_empty(),"announce return only at the front row")
                g.lineup()
                expect(g.zone_player(team,z).member_id==(starter if z==4 else 12+team),"L follows 1-6-5 then original MB returns at 4")
                g.toss()
                g.point(1-team,"fixture")
                g.lineup()
    g.queue_free()
    await process_frame
    var c:=Court.new()
    root.add_child(c)
    var members:={}
    for i in 12:members[i+1]={"slot":i}
    c.start(members,5,[0,0],1)
    for r in 6:
        for team in 2:
            c.rotations=[r,5-r]
            c.serving_side=team
            c.lineup()
            inspect(c,0)
            inspect(c,1)
            for i in 12:expect(c.owners[i].peer==i+1 and c.athletes[i].human,"online seat unchanged")
    print("Rotation / receive checks ",checked," failures ",failures)
    quit(int(failures>0))
