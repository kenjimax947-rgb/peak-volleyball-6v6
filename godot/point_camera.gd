extends RefCounted
## A short, optional broadcast shot in the existing dead-ball interval.
## Everything is read-only except the lens. No inputs, lineup or time changes.
const START:=.52
var showing:=false
var hero:=-1
var offset:=Vector3.ZERO
var point:=Vector2i(-1,-1)

func between_points(g)->bool:
    return g.mode=="match" and g.phase=="dead" and g.winner>=0 and g.phase_time>=START and not g.replaying and not g.online_active and not g.learning

func _candidate(g,p,shift:Vector3)->float:
    var pos:Vector3=p.position+shift
    if pos.z*p.side<.29 or absf(pos.x)>8.1 or absf(pos.z)>12.8:return -INF
    var ray:=Vector2(shift.x,shift.z)
    var score:=.0
    # Keep the camera and the sightline out of the net and other players.
    for q in g.athletes:
        if q==p or not q.visible:continue
        var other:=Vector2(q.position.x-p.position.x,q.position.z-p.position.z)
        var along:=ray.dot(other)/ray.length_squared()
        var gap:=other.distance_to(ray*minf(1.,along))
        if along<.0:
            # Keep nearby team-mates' faces clear of the foreground head.
            score-=4.*(1.-smoothstep(.14,.82,gap))*(1.-smoothstep(.8,5.2,other.length()))
        else:
            if gap<.46:return -INF
            score-=5.*(1.-smoothstep(.46,1.,gap))
    var forward:Vector3=-p.transform.basis.z
    score+=2.4*forward.dot(shift.normalized())
    score+=.32*smoothstep(.87,1.74,absf(pos.z))
    return score

func _select(g)->void:
    hero=-1
    var preferred:int=g.point_pose.scorer()
    var high:=-INF
    var sign_x:float=1. if (g.score[0]+g.score[1])%2 else -1.
    for p in g.athletes:
        if not p.visible or p.team!=g.winner or p.action=="dive" or p.position.y>.42:continue
        var priority:=15. if p.uid==preferred else (1.25 if p.uid==g.active else .0)
        if p.uid!=preferred:priority-=absf(p.position.z-3.6*p.side)*.05
        # Keep oblique angles available for a hitter standing against the net.
        for a in [.39,-.39,.0,.72,-.72,1.11,-1.11,1.4,-1.4,1.62,-1.62,1.95,-1.95]:
            var shift:=Vector3(sin(a*sign_x)*p.side,0.,-cos(a*sign_x)*p.side)*3.11
            var rank:=priority+_candidate(g,p,shift)
            if rank>high:
                hero=p.uid
                offset=shift
                high=rank

func frame(g,cam:Camera3D)->bool:
    showing=false
    if not between_points(g) or not g.preferences.cutaway():return false
    var key:=Vector2i(g.game_serial,g.score[0]+g.score[1])
    if key!=point:
        point=key
        _select(g)
    if hero<0:return false
    var p=g.athletes[hero]
    var at:=Vector3(p.position.x,1.345*p.model.scale.y,p.position.z)
    var dolly:float=smoothstep(START,1.76,g.phase_time)*sqrt(g.preferences.motion)
    cam.position=at+offset*(1.-.048*dolly)+Vector3.UP*.04
    if cam.position.z*p.side<.21:cam.position.z=.21*p.side
    cam.fov=40.5-dolly*1.14
    cam.look_at(at)
    showing=true
    return true

func lower_third(o)->void:
    var g=o.g
    var l=o.lobby
    var won:bool=g.winner==0
    var accent:Color=l.SKY if won else o.RED
    var team:Color=Color("1357c6") if won else Color("b62142")
    var team_name:String="农林" if won else g.tour.opponent(g.court_stage())
    var scorer:int=g.point_pose.scorer()
    var direct:bool=scorer>=0 and g.last_team==g.winner and g.last_kind in ["spike","tip","block","serve"] and g.outcome.contains("得分")
    var count:=0
    for i in range(g.report.scores.size()-1,-1,-1):
        if g.report.scores[i].won!=won:break
        count+=1
    var shift:float=35.*(1.-smoothstep(START,.68,g.phase_time))*g.preferences.motion
    var x:=58.-shift
    var y:=680.
    var badge:="我方得分" if won else "对方得分"
    if maxi(g.score[0],g.score[1])>=g.goal and absi(g.score[0]-g.score[1])>=2:badge="我方获胜" if won else "对方获胜"
    l.panel(x+15,y,193,48,team,9)
    o._txt(badge,x+111,y+23,24,o.WHITE,o.bold,1)
    var info:="第 %02d 球   /   共 %d 次触球"%[g.clutch.points_played(g.score),g.touch_total]
    if count>=2:info+="    ·    连得 %d 分"%count
    l.panel(x+199,y,426,48,Color("051528e8"),9)
    o._txt(info,x+219,y+23,20,o.WHITE,o.bold)
    o._rect(x,728,617,112,Color("041226f5"),7)
    o._rect(x,728,6,112,accent,2)
    var crest:Texture2D=l.HOME if won else g.tour.crest(g.court_stage())
    o.draw_texture_rect(crest,Rect2(x+25,742,82,82),false)
    var event_title:String=g.point_label()
    if direct and g.last_kind=="spike" and g.last_speed>=90.:event_title="重扣得分"
    if g.impact.pinned(g) and won:event_title="钉地板"
    var by:=team_name
    if direct:
        var a=g.athletes[scorer]
        by="%02d 号   %s"%[a.number(),g.Roster.player_name(a.member_id)]
    l._value(by,x+131,y+83,234,27,o.WHITE,o.bold,0)
    l._value(event_title,x+131,y+126,270,27,accent,o.bold,0)
    o._line(Vector2(x+396,750),Vector2(x+396,816),Color("4e6a83"),1.)
    if direct and g.last_speed>0.:
        o._txt("%d"%roundi(g.last_speed),x+487,779,54,o.WHITE,l.italic,1)
        o._txt("km/h",x+563,789,19,accent,o.bold,1)
    else:
        o._txt("%02d  –  %02d"%[g.score[0],g.score[1]],x+505,780,39,o.WHITE,l.italic,1)
    l.panel(1317,777,225,56,Color("031124da"),11)
    o._txt(o._key("replay")+"    回放本球",1429,805,21,o.WHITE,o.bold,1)

