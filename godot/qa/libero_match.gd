extends "res://qa/play.gd"
## -- 18 match 1 714238 quiet
## A complete 25-point set. Drive normal player controls, never set the
## score, call point(), force the server or edit the lineup mid-rally.
var last_score:=-1
var zones:=[{},{}]
var replaced:=[{},{}]
var returned:=[{},{}]
var retained:=[0,0]
var previous_six:=[[],[]]
var prior_zones:=[[],[]]
var prior_server:=-1
var prior_side:=-1
var prior_scores:=[0,0]
var starts:=0

func init_flags()->void:
    super.init_flags()
    g.match_length=25

func check_point_lineup()->void:
    # Before the next lineup, the actual players and shirt numbers must
    # still match the rally that was just played, even on match point.
    check(g.server==prior_server,"same server through the point and report")
    for team in 2:
        for slot in 6:
            var p=g.athletes[slot+team*6]
            check(p.member_id==previous_six[team][slot] and p.zone==prior_zones[team][slot],"no early change in the point celebration")

func drive()->void:
    var n:int=g.score[0]+g.score[1]
    if g.phase=="dead":check_point_lineup()
    if g.phase=="ready" and n!=last_score:
        starts+=1
        check(last_score+1==n,"one real rally per restart")
        last_score=n
        var server=g.athletes[g.server]
        check(server.zone==1 and server.team==g.serving_side and server.member_id not in [12,13],"legal first server")
        if prior_server>=0 and g.score[prior_side]>prior_scores[prior_side]:
            check(g.server==prior_server and prior_side==g.serving_side,"streak retains the server")
            if prior_server%6 in [2,5]:retained[prior_side]+=1
        for team in 2:
            var six:=[]
            prior_zones[team].clear()
            var waiting:bool=team!=g.serving_side
            var occupied:={}
            var active_middle:=-1
            for slot in 6:
                var p=g.athletes[slot+team*6]
                var member:int=p.member_id
                six.append(member)
                prior_zones[team].append(p.zone)
                check(not occupied.has(member),"six different players")
                occupied[member]=true
                if slot==1:zones[team][p.zone]=true
                if slot not in [2,5]:continue
                var cover:bool=p.zone in [6,5] or (p.zone==1 and waiting)
                var regular:int=g.roster.starters[p.uid]
                check(member==(12+team if cover else regular),"correct back and front row shirt")
                if p.zone in [1,6,5]:active_middle=slot
                if previous_six[team].is_empty():continue
                var prior:int=previous_six[team][slot]
                if member==prior:continue
                if cover:
                    check(prior==regular and prior_server==p.uid and prior_side==team and waiting and p.zone==1,"lost service before libero enters")
                    replaced[team][slot]=replaced[team].get(slot,0)+1
                else:
                    check(prior==12+team and p.zone==4 and not waiting,"same middle returns at 4")
                    returned[team][slot]=returned[team].get(slot,0)+1
            if team==0 and num==18:check(g.active==active_middle,"chosen libero stays with the rear slot")
            previous_six[team]=six
        prior_server=g.server
        prior_side=g.serving_side
        prior_scores=g.score.duplicate()
    super.drive()

func done()->void:
    check_point_lineup()
    print("Full set starts ",starts," rotations ",zones," entrances ",replaced," returns ",returned," middle re-serves ",retained)
    check(g.goal==25 and maxi(g.score[0],g.score[1])>=25 and starts==g.score[0]+g.score[1],"complete 25 point set")
    for team in 2:
        check(zones[team].size()==6,"all setter positions visited")
        check(replaced[team].size()==2 and returned[team].size()==2,"both middle slots cycled")
    await super.done()
