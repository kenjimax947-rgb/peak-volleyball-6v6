extends RefCounted
## Compare available plays from the *visible* first pass. No future contact
## samples, blocker assignments, trajectory edits or random route roulette.
const Air=preload("res://air.gd")
const FLAT=1
const QUICK=2
const BACK=3
const HIGH=4
const PIPE=5
var recent:=[[],[]]

func begin()->void:
    recent=[[],[]]

func record(team:int,route:int,who:int)->void:
    recent[team].push_front(Vector2i(route,who))
    if recent[team].size()>3:recent[team].pop_back()

func _repetition(team:int,route:int,who:int)->float:
    var cost:=.0
    for i in recent[team].size():
        var used:Vector2i=recent[team][i]
        if route==used.x:cost+=.71/(i+1)
        if who==used.y:cost+=.25/(i+1)
    return cost

func _block(g,team:int,x:float,quick:bool)->float:
    # Count a closing middle and a pin twice when they form a double block.
    # A blocker defending several metres off the tape is much less of a threat.
    var total:=.0
    for b in g.cpu.players(g,1-team):
        if not b.visible or b.shirt_id>=12 or b.zone not in [2,3,4] or b.action=="dive":continue
        var next:float=b.position.x+clampf(b.velocity.x*.17,-.84,.84)
        var span:=1.92 if quick else 2.49
        var cover:=1.-smoothstep(.22,span,absf(next-x))
        var depth:=1.-.84*smoothstep(.65,3.72,absf(b.position.z))
        total+=cover*depth*(1.-.28*b.fatigue())
    return total

func _fit(role:int,route:int)->float:
    match route:
        FLAT,HIGH:return .39 if role in [0,3] else -.16
        QUICK:return .48 if role in [2,5] else -.42
        BACK:return .51 if role==4 else (.08 if role in [2,5] else -.18)
        PIPE:return .35 if role in [0,3,4] else -.36
    return .0

# Give the current player's run extra weight, especially after a few sets
# elsewhere. Read the last three actual deliveries once per athlete, not
# once per candidate or mid-pass reconsideration.
func _involvement(p)->float:
    var missed:=0
    for item in recent[0]:
        if item.y==p.uid:break
        missed+=1
    var weight:=.86+.26*missed
    if missed==0 and not recent[0].is_empty():weight*=.42
    return weight*(1.-smoothstep(.27,.84,p.fatigue()))

func _reason(code:int,pressure:float,bad:bool,behind:bool,late:bool)->String:
    if bad:return "一传不到位"
    if code==HIGH:return "等攻手到位" if late else "高球调整"
    if code==PIPE:return "前排被盯" if behind else "后排有机会"
    if pressure<.56:return ["","左翼空当","中路空当","右翼空当"][code]
    if code==QUICK:return "一传到位"
    return "抢边攻节奏" if code==FLAT else "拉开拦网"

func options(g,b,request:int=-1)->Array:
    var team:int=b.team
    var first:Vector3=b.origin*b.side
    var eta:float=maxf(.0,g.cpu.arrival-g.clock)
    var poor:bool=first.z>2.68 or first.z<.22 or absf(first.x)>3.16 or b.pass_quality<.52
    var quick:bool=not poor and first.z<2.26 and first.x>-.76 and first.x<2.35 and b.pass_quality>.72
    var emergency:bool=absf(first.x)>2.35 or first.z>2.25
    var heat:=[.0]
    for code in range(1,6):
        var x:float=b._contact(code,b.origin).x
        heat.append(_block(g,team,x,code==QUICK))
    var tight:bool=minf(heat[FLAT],minf(heat[QUICK],heat[BACK]))>.48
    var plays:=[]
    var read_strength:=clampf(.72+.28*g.cpu.skill(g,team),.72,1.3)
    for p in g.cpu.players(g,team):
        if p.uid==b.setter or p.shirt_id>=12 or not p.visible:continue
        var back:bool=p.zone in [1,5,6]
        var asking:bool=p.uid==request
        var priority:=.0
        if (team==0 or g.networked) and request<0 and p.human and g.mode=="match" and not g.autopilot and p.shirt_id%6!=1:
            priority=_involvement(p)
        for code in ([PIPE] if back else [FLAT,QUICK,BACK,HIGH]):
            if poor and code!=HIGH and not (asking and back):continue
            if code==QUICK and not quick:continue
            if code==BACK and first.x>2.67:continue
            var at:Vector3=b._contact(code,b.origin)
            var dest:Vector3=b._foot(at)
            var dist:=Air.horizontal(dest-p.position).length()
            var needed:float=dist/(6.24*p.speed_factor())+.13
            if p.action=="dive":needed+=maxf(.12,.84-p.swing)
            if p.airborne or p.prep>=.0:needed+=.4
            var lead:float=b._tempo(code,Air.horizontal(at-b.origin).length(),.92)-.47
            var slack:float=eta+lead-needed
            if slack<-.07 and code!=HIGH and not (asking and back):continue
            var score:float=[.0,1.27,1.36,1.26,.44,.82][code]
            score+=_fit(p.shirt_id%6,code)-.056*dist
            score-=1.84*p.fatigue()+1.18*clampf(-slack+.14,.0,1.8)
            score+=clampf((p.power_factor()-1.)*1.32,-.33,.47)
            score+=clampf((p.contact_height(3.)-3.)*.54,-.13,.56)
            score-=_repetition(team,code,p.uid)
            if code==PIPE:
                score+=(.52 if tight else .0)-.32*heat[PIPE]*read_strength
                if emergency:score-=.94
            else:
                score-=1.19*heat[code]*read_strength
                if code==HIGH and emergency:score+=.97
                if code==QUICK and p.human:score-=.16
            if priority>0.:
                # Late, exhausted or double-blocked runners still need cover.
                # An attack behind the three-metre line bypasses the pins.
                var lane:float=1.15 if back else 1.-smoothstep(.85,1.63,heat[code])
                if code==HIGH and p.shirt_id%6 not in [0,3]:lane*=.29
                score+=priority*lane*smoothstep(-.04,.30,slack)
            if asking:
                # A human request wins among viable lanes. Favour their
                # familiar pin so the approach does not change underfoot.
                score+=9.+1.75*_fit(p.shirt_id%6,code)
                if code==HIGH and not emergency and slack>.72:score-=.26
            var reason:=_reason(code,heat[code],poor,tight,slack<.72)
            if asking:reason="响应要球"
            plays.append({"route":code,"who":p.uid,"score":score,"pressure":heat[code],"reason":reason})
    plays.sort_custom(func(a,c):return a.score>c.score)
    return plays
