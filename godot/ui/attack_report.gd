extends RefCounted
## One entry per completed free spike. Use the actual outgoing impulse
## and the first bounce, never the aim preview or a defender's rebound.
const Air=preload("res://air.gd")
const COURT=Rect2(194,235,360,360)
const STEP=40.
const FACE=Color("112f4c")
const EDGE=Color("325678")
const DEFENSE=Color("ffb574")
var rows:Array=[]
var _first_defense:=Vector3.INF
var _shot:Dictionary={}
var _blocked:=false
var _changed:=false
var _marks:Array=[]

func reset()->void:
    rows.clear()
    _marks.clear()
    _clear_shot()

func _clear_shot()->void:
    _shot={}
    _first_defense=Vector3.INF
    _blocked=false
    _changed=false

func touch(g,ev:Dictionary)->void:
    if g.mode!="spike" or g.learning:return
    if g.phase!="live" and g.attempts<=rows.size():return
    if ev.id==g.active and ev.move in ["spike","tip"]:
        _shot={"label":_style(ev),"speed":ev.v.length()*3.6,"height":ev.at.y}
        _first_defense=Vector3.INF
        _blocked=false
        _changed=false
    elif not _shot.is_empty():
        _changed=true
        if ev.id>=6 and not _first_defense.is_finite():_first_defense=ev.get("at",Vector3.INF)
        if ev.move=="block" and ev.id!=g.active:_blocked=true

func _style(ev:Dictionary)->String:
    if ev.move=="tip":return "探手轻吊"
    var timing:String=ev.get("timing","")
    if timing in ["高点压腕","抢点平打","收力轻打"]:return timing
    match ev.get("take",""):
        "cut":return "切腕变线"
        "power":return "高点重扣"
    return timing if timing!="" else "常规扣球"

func _outcome(g,blocked:bool,changed:bool)->String:
    if _shot.is_empty():return "挥空" if g.last_miss!="" else "未扣球"
    if g.outcome=="对方救起":return "对方救起"
    if blocked:
        if not g.success_this_point:return "被拦回"
        return "打手出界" if g.outcome=="出界" else "打手得分"
    if changed:return "碰身得分" if g.success_this_point else "变向失分"
    if g.success_this_point:return "擦网得分" if g.last_was_net else "直接得分"
    if g.outcome=="球落本方" or g.outcome=="触网落地":return "下网" if g.last_was_net else "落本方"
    return g.outcome

func point(g,last_event:Dictionary={})->void:
    if g.mode!="spike" or g.learning or g.attempts<=rows.size():return
    # A successful defensive dig can dispatch 'point' before 'touch'.
    var changed:bool=_changed or g.last_touch!=g.active or g.last_kind not in ["spike","tip"]
    var blocked:bool=_blocked or (g.last_kind=="block" and g.last_touch!=g.active)
    var row:Dictionary=_shot.duplicate()
    row.success=g.success_this_point
    row.result=_outcome(g,blocked,changed)
    row.floor=Vector3.INF
    row.defense=Vector3.INF
    var p:Vector3=g.last_floor
    if not _shot.is_empty() and not changed and p.is_finite() and p.z<=.0 and Air.in_bounds(p):
        row.floor=p
    elif not _shot.is_empty() and changed:
        # A dig can whistle the play dead before its touch event reaches
        # the HUD. The matching strike record already exists in that case.
        if not _first_defense.is_finite() and g.last_touch>=6 and last_event.get("id",-1)==g.last_touch:
            _first_defense=last_event.get("at",Vector3.INF)
        var d:=_first_defense
        if d.is_finite() and absf(d.x)<=4.84 and d.z>=-9.18 and d.z<=.43:row.defense=d
    rows.append(row)
    if row.floor.is_finite() or row.defense.is_finite():_layout_marks()
    _clear_shot()

func _layout_marks()->void:
    _marks.clear()
    var spots:={}
    for i in rows.size():
        var p:Vector3=rows[i].floor
        if not p.is_finite():p=rows[i].defense
        if p.is_finite():spots[i]=Vector2(COURT.get_center().x+p.x*STEP,COURT.end.y+p.z*STEP)
    for i in spots:_mark(i,spots[i],spots)

func _mark(index:int,spot:Vector2,spots:Dictionary)->void:
    # Keep the actual dot fixed. Move just its numbered badge when
    # multiple balls hit the same target or the dot sits on a sideline.
    var bounds:=COURT.grow(-16.)
    for radius in [0.,38.,74.,110.,146.,182.,218.,254.]:
        for i in 1 if radius==.0 else 24:
            var pos:Vector2=spot+Vector2.UP.rotated(i*TAU/24.)*radius
            if not bounds.has_point(pos):continue
            var free:=true
            for j in spots:
                if j!=index and pos.distance_to(spots[j])<21.:
                    free=false
                    break
            if not free:continue
            for other in _marks:
                if pos.distance_to(other.pos)<35.:
                    free=false
                    break
            if free:
                _marks.append({"index":index,"spot":spot,"pos":pos})
                return

func _map(o,hover:int)->void:
    o.lobby.panel(100,168,530,508,Color("0b223b"),22,EDGE)
    o._txt("对方半场",135,201,26,o.WHITE,o.bold)
    o.draw_circle(Vector2(344,202),8.,o.CYAN,true,-1.,true)
    o._txt("落点",361,202,21,o.CYAN,o.bold)
    o.draw_circle(Vector2(457,202),8.,DEFENSE,false,3.,true)
    o._txt("对手触球",475,202,21,DEFENSE,o.bold)
    o.draw_rect(COURT,Color("13557a"))
    o.draw_rect(Rect2(194,475,360,120),Color("196d8a"))
    for x in [314.,434.]:
        for i in 20:o._line(Vector2(x,235+i*18),Vector2(x,244+i*18),Color("78b4cc8e"),2.)
    for z in [9,6,3]:
        var y:float=COURT.end.y-z*STEP
        o._txt("%d m"%z,171,y+4.,20,o.MUTED,o.bold,2)
        if z<9:o._line(Vector2(194,y),Vector2(554,y),Color("b9e4f6") if z==3 else Color("78b4cc8e"),2.)
    o.draw_rect(COURT,Color("bfeafa"),false,2.,true)
    o._line(Vector2(182,595),Vector2(566,595),o.WHITE,5.)
    o._txt("球网",171,595,20,o.WHITE,o.bold,2)
    for i in 3:o._txt(["左路","中路","右路"][i],254+i*120,635,21,o.MUTED,o.bold,1)
    for m in _marks:
        if m.pos!=m.spot:
            o._line(m.pos,m.spot,o.INK,5.)
            o._line(m.pos,m.spot,o.WHITE,2.)
            o.draw_circle(m.spot,6.,o.INK,true,-1.,true)
            o.draw_circle(m.spot,4.,DEFENSE if rows[m.index].defense.is_finite() else o.CYAN,true,-1.,true)
    for m in _marks:
        if hover==m.index:o.draw_arc(m.pos,21.,0.,TAU,32,o.WHITE,3.,true)
        _number(o,m.index,m.pos,o.YELLOW if hover==m.index else o.CYAN)

func _number(o,id:int,pos:Vector2,color:Color)->void:
    o.draw_circle(pos,17.,o.INK,true,-1.,true)
    if rows[id].defense.is_finite():
        o.draw_circle(pos,15.,DEFENSE,false,2.6,true)
        o._txt(str(id+1),pos.x,pos.y,22,DEFENSE,o.bold,1)
        return
    o.draw_circle(pos,15.,color,true,-1.,true)
    o._txt(str(id+1),pos.x,pos.y,22,o.INK,o.bold,1)

func _table(o,g,hover:int)->void:
    o.lobby.panel(650,168,850,508,Color("0b223b"),10,EDGE)
    var headers:=["球次","出手","球速 km/h","击点 m","距网 m","结果"]
    var cols:=[707,829,996,1141,1267,1406]
    for i in cols.size():o._txt(headers[i],cols[i],201,21,o.MUTED,o.bold,1)
    for i in rows.size():
        var row:Dictionary=rows[i]
        var y:=246.+50.*i
        if hover==i or i%2==0:o._rect(664,y-23.,822,46,Color("245170") if hover==i else FACE,5)
        if row.floor.is_finite() or row.defense.is_finite():_number(o,i,Vector2(cols[0],y),o.YELLOW if hover==i else o.CYAN)
        else:o._txt(str(i+1),cols[0],y,22,o.MUTED,o.bold,1)
        o._txt(row.get("label","—"),cols[1],y,24,o.WHITE,o.bold,1)
        o._txt("%.1f"%row.speed if row.has("speed") else "—",cols[2],y,25,o.WHITE,o.bold,1)
        o._txt("%.2f"%row.height if row.has("height") else "—",cols[3],y,24,o.WHITE,o.bold,1)
        var spot:Vector3=row.floor if row.floor.is_finite() else row.defense
        var shade:Color=o.CYAN if row.floor.is_finite() else DEFENSE if row.defense.is_finite() else o.SOFT
        o._txt("%.2f"%absf(spot.z) if spot.is_finite() else "—",cols[4],y,24,shade,o.bold,1)
        o.lobby._value(row.result,cols[5],y,144,23,o.YELLOW if row.success else o.RED,o.bold)
    o._line(Vector2(680,622),Vector2(1470,622),EDGE,2.)
    var stats:="起跳 %d     空中击球 %d     挥空 %d     钉地板 %d     拦网得分 %d"%[g.approaches,g.airborne_hits,g.missed_swings,g.floor_pins,g.block_points]
    o.lobby._value(stats,1075,649,784,21,o.MUTED,o.bold)

func draw(o,g)->void:
    o.draw_rect(Rect2(-o.origin/o.unit,o.size/o.unit),Color("030f24d9"))
    o.lobby.panel(74,56,1452,798,Color("061627fa"),26,EDGE)
    o.lobby.panel(100,56,310,6,o.YELLOW,2)
    o._txt("扣球复盘",119,110,48,o.WHITE,o.lobby.headline)
    o.lobby._value("自由扣球  /  "+g.human.title(),351,112,328,24,o.CYAN,o.bold,0)
    var highest:float=g.top_contact
    for row in rows:highest=maxf(highest,row.get("height",0.))
    var items:=[["成功","%d / %d"%[g.successes,g.attempts]],["最快扣球","%.1f km/h"%g.top_spike if g.top_spike>0. else "—"],["最高击点","%.2f m"%highest if highest>0. else "—"]]
    for i in items.size():
        var x:=706.+262.*i
        o._line(Vector2(x,90),Vector2(x,134),EDGE,2.)
        o._txt(items[i][0],x+24.,113,21,o.MUTED,o.bold)
        o.lobby._value(items[i][1],x+239.,111,121 if i else 153,32,o.YELLOW if i==0 else o.WHITE,o.bold,2)
    var hover:=-1
    if not g.pad.active and not g.paused_play and g.pause_panel=="":
        var mouse:Vector2=(o.get_local_mouse_position()-o.origin)/o.unit
        if Rect2(664,221,822,400).has_point(mouse):hover=floori((mouse.y-221.)/50.)
        for mark in _marks:
            if mouse.distance_to(mark.pos)<=17.:hover=mark.index
    _map(o,hover)
    _table(o,g,hover)
    var id:int=g.reward_jersey()
    var reward:="%02d 号 %s    训练点 +%d"%[id,g.Roster.player_name(g.Roster.home_id(id)),g.reward_points]
    if g.reward_points==0:reward="至少成功 1 球可获训练点"
    if g.reward_tickets>0:reward+="    招募券 +%d"%g.reward_tickets
    if g.growth_write_failed:reward="存档写入失败"
    o.lobby.icon(9,131,717,34,o.YELLOW)
    o.lobby._value(reward,166,718,644,23,o.RED if g.growth_write_failed else o.YELLOW,o.bold,0)
    o.lobby._value("训练点  %d"%g.growth.available(id),1030,718,205,22,o.CYAN,o.bold,2)
    o.lobby._value("本机战绩    %d 场比赛    %d 场胜利"%[g.matches,g.wins],1480,718,410,21,o.MUTED,o.text_font,2)
    o._button("start","再练 8 球",106,758,332,68,false,true,27)
    o._button("replay","上一球回放",458,758,332,68,true,false,25)
    o._button("upgrade","球员升级",810,758,332,68,false,false,25)
    o._button("back","返回大厅",1162,758,332,68,false,false,25)
