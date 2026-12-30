extends RefCounted
## A match-day rotation card before contact, then the smaller live radar.
## Read actual world positions so that pre-serve movement is visible.
const INK=Color("061426f5")
const LINE=Color("5384a7")
const ORANGE=Color("ffb679")
const MINT=Color("78f7ce")
const SLOT=["左路","中路","右路"]
var occupied:=Rect2()

func changes(o,g)->void:
    if g.preferences.guide==0 or g.paused_play:return
    var entries:Array=g.reception.changes(g,0)+g.reception.changes(g,1)
    if entries.is_empty():return
    var x:float=1092.+(1.-smoothstep(.52,.71,g.phase_time))*55.*g.preferences.motion
    var y:=35.
    for i in mini(entries.size(),2):
        var e:Dictionary=entries[i]
        var live:=int(e.to)
        var shirt:=int(e.from)
        var team:="我方" if e.team==0 else "对方"
        var tint:Color=MINT if e.team==0 else ORANGE
        var reason:="同位换人"
        if live==12+e.team:reason="自由人代防"
        elif shirt==12+e.team:reason="副攻回前排" if e.zone==4 else "自由人休息"
        o._rect(x,y,453,119,INK,8,LINE)
        o._rect(x,y+10,5,99,tint,2)
        if e.team==0:
            var n:int=g.Roster.number(live)
            o.lobby.portrait(n,Rect2(x+13,y+13,95,95),Color.WHITE,g.scout.wearing(n))
        else:
            o.draw_texture_rect(g.tour.crest(g.court_stage()),Rect2(x+19,y+19,81,81),false)
        o._txt(team+"  ·  "+reason,x+123,y+33,20,tint,o.bold)
        o._txt("下一球   %d 号位"%e.zone,x+430,y+33,18,o.MUTED,o.bold,2)
        o._txt("%02d 下"%g.Roster.number(shirt),x+123,y+78,23,o.MUTED,o.bold)
        o._txt("→",x+201,y+76,26,tint,o.bold)
        o._txt("%02d 上  %s"%[g.Roster.number(live),g.Roster.player_name(live)],x+246,y+78,24,o.WHITE,o.bold)
        y+=128.
    if entries.size()>2:o._txt("另有 %d 人轮换"%(entries.size()-2),x+431,y+12,18,o.WHITE,o.bold,2)

func reception(o,g)->bool:
    occupied=Rect2()
    if g.mode!="match" or g.phase not in ["ready","toss"] or g.serving_side!=1 or g.preferences.guide==0:return false
    occupied=Rect2(1244,34,310,377)
    var setter=g.athletes[1]
    o._rect(1244,34,310,377,INK,9,LINE)
    o._txt("接发站位",1264,61,22,o.WHITE,o.bold)
    o._txt("二传在 %d 号位"%setter.zone,1533,61,19,o.CYAN,o.bold,2)
    o._rect(1264,87,270,224,Color("164867"),1,Color("90c3d8"))
    o._rect(1265,89,268,72,Color("225579"),0)
    o._line(Vector2(1265,162),Vector2(1533,162),Color("95b4c6"),1.5)
    o._line(Vector2(1258,87),Vector2(1540,87),o.WHITE,3.)
    var passers:=[]
    var sub_note:=""
    for p in g.athletes.slice(0,6):
        var pt:=Vector2(1399.+p.position.x*30.,87.+p.position.z*24.88)
        var tint:Color=o.WHITE
        if g.reception.passes(p):
            passers.append([p.position.x,p.number()])
            tint=o.CYAN
        if p.shirt_id==12:
            tint=MINT
            sub_note="%02d 号代防 %02d 号"%[p.number(),g.Roster.number(g.field_starters[p.uid])]
        if p==setter and p.zone in [1,5,6]:
            var to:=Vector2(1433,125)
            var direction:=pt.direction_to(to)
            if to.distance_to(pt)>43.:
                for k in range(17,int(to.distance_to(pt))-10,9):
                    o._line(pt+k*direction,pt+(k+5)*direction,Color(o.WHITE,.65),2.)
                o._line(to,to-direction.rotated(.6)*9.,o.WHITE,2.)
                o._line(to,to-direction.rotated(-.6)*9.,o.WHITE,2.)
        if p==g.human:o.draw_arc(pt,17.,0.,TAU,32,o.YELLOW,2.4,true)
        o.draw_circle(pt,14.4,INK)
        o.draw_circle(pt,12.9,tint if p!=g.human else o.YELLOW)
        o._txt("%02d"%p.number(),pt.x,pt.y,17,o.INK,o.digits,1)
    passers.sort()
    var nums:=PackedStringArray()
    for entry in passers:nums.append("%02d"%entry[1])
    o._txt("一传",1263,339,19,o.CYAN,o.bold)
    o._txt("   /   ".join(nums),1533,339,21,o.WHITE,o.digits,2)
    if sub_note=="":sub_note="自由人休息  ·  副攻接发"
    o._txt(sub_note,1399,381,20,MINT,o.bold,1)
    return true

func zones(o,g)->void:
    if g.mode not in ["match","spike"] or g.phase=="dead":return
    var read:String=g.cpu.rival.press
    if read!="" and g.preferences.guide>0:
        var col:=["left","center","right"].find(read)
        if col>=0:o._rect(1401.+41.33*col,64,41.,108,Color("fc7c4b73"),1)
        else:o._rect(1402,136,122,37,Color("fc7c4b73"),1)
    if g.plan.lane!=0:
        var x:float=1402.+41.33*(g.plan.lane-1)
        o._rect(x,64,40.,108,Color("deff4436"),1,o.YELLOW)
    if g.plan.shape!=1 and g.preferences.guide>0:
        var y:=226. if g.plan.shape==0 else 266.
        for j in 10:o._line(Vector2(1404.+12*j,y),Vector2(1411.+12*j,y),MINT,2.)

func cues(o,g,large:bool)->void:
    if g.mode not in ["match","spike"] or g.phase=="dead" or g.paused_play or g.learning or g.autopilot:return
    if g.preferences.guide==0 and g.plan.lane==0:return
    var y:=419. if large else 326.
    var r=g.cpu.rival
    var attack:bool=g.plan.can_aim(g)
    var ready:bool=g.phase in ["ready","toss"]
    var guard:bool=g.plan.can_guard(g) and (ready or g.cpu.duty=="set" or g.cpu.duty=="spike")
    var read_wall:String=g.cpu.wall_label(g) if attack and not g.serving() else ""
    var is_setter:bool=g.tactics.can_select(g) and not g.serving()
    var pad:bool=g.pad.active
    var show_read:bool=r.press!="" and (attack or g.approach_pending() or ready)
    if read_wall!="" and g.preferences.guide>0 and not g.assist.swing.reading(g):
        occupied=Rect2(1244,y,310,47)
        o._rect(1244,y,310,47,INK,6,ORANGE)
        o._txt("对方拦网",1261,y+23,19,o.MUTED,o.bold)
        o._txt(read_wall,1536,y+23,22,ORANGE,o.bold,2)
        y+=53.
    elif show_read and g.preferences.guide>0:
        occupied=occupied.merge(Rect2(1244,y,310,47)) if large else Rect2(1244,y,310,47)
        o._rect(1244,y,310,47,INK,6,ORANGE)
        o._txt("对方"+r.label(),1261,y+23,20,ORANGE,o.bold)
        o._txt(r.hint(),1536,y+23,20,o.WHITE,o.bold,2)
        y+=53
    if not attack and not guard:return
    if not attack and is_setter and pad:return
    if not attack and g.preferences.guide==0:return
    var index:int=g.plan.lane-1 if attack else g.plan.shape
    var text:String=("发球方向" if g.serving() else "进攻方向") if attack else "防扣站位"
    var note:="滚轮  /  1  2  3" if attack else "7  8  9"
    if pad:note="十字键  ←  →"
    if not attack and not pad and not is_setter:note="滚轮  /  7  8  9"
    if attack and not pad and g.plan.lane>0:note="鼠标微调"
    var panel:=Rect2(1244,y,310,94)
    occupied=occupied.merge(panel) if occupied.has_area() else panel
    o._rect(1244,y,310,94,INK,8,LINE)
    o._txt(text,1261,y+24,20,o.WHITE,o.bold)
    o._txt(note,1535,y+24,18,o.MUTED,o.bold,2)
    for j in 3:
        var active:bool=index==j
        var x:=1257.+96*j
        var highlight:Color=o.YELLOW if attack else MINT
        o._rect(x,y+46,91,35,highlight if active else Color("1d3851"),5)
        var name:String=SLOT[j] if attack else g.plan.BLOCK[j]
        o._txt(name,x+45,y+63,19,o.INK if active else o.WHITE,o.bold,1)
    if ready and g.serving_side==0:
        var p=g.athletes[g.server]
        if p.uid in [2,5]:
            occupied.size.y+=51.
            o._rect(1244,y+100,310,45,INK,6,LINE)
            o._txt("副攻发球  ·  换发后自由人上场" if not g.libero_rest else "副攻发球  ·  自由人休息",1399,y+122,18,MINT,o.bold,1)
