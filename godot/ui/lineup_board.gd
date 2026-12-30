extends RefCounted
## The court shows live shirts in rotational order. The bench keeps the
## original six slots stable, even when a libero is covering a middle.
const Roster=preload("res://roster.gd")
const Reception=preload("res://reception.gd")
const Formation=preload("res://ui/rotation_board.gd")
const ROWS=[4,3,2,5,6,1]
const INK=Color("061425")
const PAPER=Color("f6fbff")
const LIME=Color("deff44")
const SKY=Color("68e5ff")
const GRAY=Color("afc5da")
const DIVIDER=Color("a1d9f337")
const GREEN=Color("68efb2")
const ORANGE=Color("ffb064")
const RED=Color("ff8b80")
const WIDTH=784.
const LEFT=54.
const RIGHT=864.
const EDGE=1546.
var s
var g
var l
var away:bool
var playing:bool
var waiting:bool
var team:int
var offset:int
var selected:int
var libero:int
var cover:=-1
var serving:bool

func render(lobby)->void:
    l=lobby
    s=l.s
    g=l.g
    away=g.roster_away
    playing=g.paused_play and g.mode=="match" and not g.learning
    waiting=playing and g.phase!="ready"
    team=int(away)
    offset=team*6
    libero=12+team
    selected=Roster.ORDER[g.roster_row] if g.roster_row in range(6) else (-1 if playing and not away else Roster.ORDER[0])
    # During the dead ball, rotations and serving_side have already stepped
    # forward. The current server and six athletes still describe this point.
    serving=(g.athletes[g.server].team==team) if playing else not away
    for slot in 6:
        if _current(slot)==libero:cover=slot
    _header()
    if g.roster_rotation>=0:
        Formation.new().render(self)
        return
    _court()
    _libero()
    _bench()
    _compare()
    _controls()

func _starter(slot:int)->int:
    if waiting and g.field_starters.size()==12:return g.field_starters[slot+offset]
    return g.roster.starters[slot+offset]

func _second(slot:int)->int:
    var first:=slot+offset
    return first+14 if _starter(slot)==first else first

# Choosing a reserve in the lobby enters them only when play starts.
# Keep the stored team sheet on the right and preview the six on the left.
func _entry(slot:int)->int:
    if not playing and not away and g.jersey!=18 and g.active==slot:
        return Roster.home_id(g.jersey)
    return _starter(slot)

func _current(slot:int)->int:
    if playing:return g.athletes[offset+slot].member_id
    return libero if slot==5 else _entry(slot)

func _zone(slot:int)->int:
    return g.athletes[offset+slot].zone if playing else slot+1

func _pending(slot:int)->bool:
    return waiting and g.roster.starters[offset+slot]!=_starter(slot)

func _mine(id:int)->bool:
    if away:return false
    return g.human.member_id==id if playing else g.jersey==Roster.number(id)

func _header()->void:
    var pad:Vector2=s.origin/s.unit
    s._rect(-pad.x,-pad.y,1600+2*pad.x,900+2*pad.y,INK,0)
    s._rect(-pad.x,-pad.y,1600+2*pad.x,96+pad.y,Color("0a213a"),0)
    for i in 4:l.panel(744.+i*36,0,26,95,Color("13324d"),30)
    s._rect(0,95,1600,2,DIVIDER,0)
    l.panel(57,94,188,5,LIME,2)
    var preview:bool=g.roster_rotation>=0
    s._txt("接发站位" if preview else ("临场换人" if playing else "阵容管理"),56,45,44,PAPER,l.headline)
    s._rect(277,24,2,48,DIVIDER,0)
    var badge:Texture2D=g.tour.crest(g.court_stage()) if away else l.HOME
    s.draw_texture_rect(badge,Rect2(305,17,62,62),false)
    var club:String=g.tour.opponent(g.court_stage()) if away else "农林"
    l._value(club,384,46,267,30,PAPER,s.bold,0)
    if playing:
        s._txt("%02d  –  %02d"%[g.score[team],g.score[1-team]],710,47,30,SKY,s.digits,2)
    var state:="对方阵容  ·  只读" if away else ("换人下一球生效" if waiting else "换人立即生效" if playing else "首发预览  ·  13 人")
    if preview:state="接发预览" if away or not waiting else "预计上场阵容"
    s._button("receive_view",("返回换人" if preview else "接发图") + ("" if g.pad.active else "   T"),742,20,171,55,false,false,22)
    s._txt(state,1147,47,23,ORANGE if waiting and not away else SKY,s.bold,2)
    s._button("roster_side","查看我方" if away else "查看对手",1184,20,173,55,false,false,22)
    s._button("dismiss","返回  B" if g.pad.active else "返回  ESC",1371,20,175,55,false,true,22)

func _court()->void:
    s._txt("轮转阵型" if playing else "开场阵型",LEFT,142,30,PAPER,l.headline)
    var desc:="发球轮" if serving else "接发轮"
    if g.phase=="dead" and playing:desc="上一球  ·  "+desc
    if not serving:desc+="   /   双主攻和自由人接发" if cover>=0 else "   /   双主攻和后排副攻接发"
    s._txt(desc,LEFT+WIDTH-10,144,21,SKY,s.bold,2)
    # White tape, two antennas and a short dashed extension of the attack line.
    s._rect(LEFT,187,WIDTH,381,Color("145263"),4)
    s._rect(LEFT+2,190,WIDTH-4,184,Color("1b6575"),0)
    for i in 6:
        var x:=LEFT+12.+i*130.
        l.panel(x,193,79,370,Color("83f2f008"),76)
    s._rect(LEFT+1,188,WIDTH-2,380,Color.TRANSPARENT,2,Color("86d7da"),3)
    s._line(Vector2(LEFT,376),Vector2(LEFT+WIDTH,376),Color("8bdbde"),3.)
    for x in [LEFT,LEFT+WIDTH]:
        for i in 2:
            s._rect(x-3,167+i*10,6,10,RED if i==0 else PAPER,0)
        for i in 2:
            s._rect(x+(-11.-9*i if x==LEFT else 5.+9*i),374,6,3,Color("83cbd4"),0)
    s._rect(LEFT-4,184,WIDTH+8,7,PAPER,1)
    for crossing in [LEFT+266.,LEFT+516.]:
        _rotation_arrow(Vector2(crossing,199),Vector2.RIGHT)
        _rotation_arrow(Vector2(crossing,558),Vector2.LEFT)
    _rotation_arrow(Vector2(LEFT+11,356),Vector2.UP)
    _rotation_arrow(Vector2(LEFT+WIDTH-11,397),Vector2.DOWN)
    for i in 6:
        var zone:int=ROWS[i]
        var slot:int=g.zone_player(team,zone).uid-offset if playing else zone-1
        _court_card(slot,zone,LEFT+21.+250.*(i%3),208. if i<3 else 397.)

func _rotation_arrow(at:Vector2,dir:Vector2)->void:
    var across:=dir.orthogonal()*5.
    for step in [0.,9.]:
        var tip:Vector2=at+dir*step
        var tail:=tip-dir*6.
        s.draw_polyline(PackedVector2Array([tail-across,tip,tail+across]),Color("91e5da"),2.6,true)

func _face(id:int,x:float,y:float,d:float)->void:
    if away:
        s.draw_texture_rect(l.LIBERO if id==libero else l.SHIRT,Rect2(x,y,d,d),false)
        s._txt(str(Roster.number(id)),x+.5*d,y+.541*d,roundi(.34*d),INK if id==libero else PAPER,l.jersey_font,1)
    else:
        var n:=Roster.number(id)
        var kit:int=g.scout.wearing(n)
        l.portrait(n,Rect2(x,y,d,d),Color.WHITE,kit)
        if kit>0:s._rect(x,y+d-3,d,3,[SKY,Color("c198ff"),Color("ffcd74")][kit-3],1)

func _court_card(slot:int,zone:int,x:float,y:float)->void:
    var id:=_current(slot)
    var mine:bool=_mine(id) or (not playing and not away and id==libero and g.active==slot)
    var focus:=selected==slot
    var hot:bool=l._action("benchfocus_"+str(slot),Rect2(x,y,240,150))
    var edge:=PAPER if hot else LIME if focus else SKY if id==libero else Color("639bb9")
    var bg:=Color("07519a") if focus else Color("103c5c") if id==libero else Color("0b2743")
    s._rect(x,y+5,240,150,Color("03212e7e"),8)
    s._rect(x,y,240,150,bg,8,edge,3 if hot or focus else 1)
    if away:
        l.panel(x+6,y+5,116,141,Color("b5e3ff12"),39)
    else:
        s._rect(x+3,y+3,113,144,Color("050c1e"),4)
        l.panel(x+78,y+4,46,30,Color("5ea0d642"),9)
    _face(id,x+3,y+34,113.)
    s._rect(x+9,y+9,69,30,LIME if focus else Color("061626"),4)
    s._txt("%d 号位"%zone,x+43,y+23,19,INK if focus else PAPER,s.bold,1)
    var n:=Roster.number(id)
    s._txt("%02d"%n,x+121,y+31,40,PAPER,l.italic)
    s._txt(Roster.job(id),x+226,y+31,20,SKY,s.bold,2)
    s._txt(Roster.player_name(id),x+119,y+72,27,PAPER,s.bold)
    var pass_lane:bool=Reception.passes(g.athletes[offset+slot]) if playing else slot in [0,3,5]
    var duty:="发球" if serving and zone==1 else "一传" if not serving and pass_lane else ""
    if mine:
        l.panel(x+13,y+112,88,30,LIME,6)
        s._txt("主控",x+57,y+126,19,INK,s.bold,1)
    if id==libero and serving:duty="替 %02d 号"%Roster.number(_entry(slot))
    if _pending(slot):duty="下球 %02d"%Roster.number(_second(slot)) if id!=libero else "副攻待换"
    if duty=="":duty="%d cm"%Roster.height_cm(id) if not playing else "体力"
    s._txt(duty,x+120,y+(102 if playing else 116),20,ORANGE if _pending(slot) else SKY if id==libero or duty in ["发球","一传"] else GRAY,s.bold)
    if playing:_energy(id,x+119,y+130,108)

func _energy(id:int,x:float,y:float,w:float)->void:
    var value:float=g.stamina.value(id)
    var tint:=RED if value<35. else ORANGE if value<61. else GREEN
    s._rect(x,y-4,w-42,8,Color("455a72"),3.)
    if value>0.:s._rect(x,y-4,maxf(2.,(w-42)*value*.01),8,tint,3.)
    s._txt(str(roundi(value)),x+w,y,19,tint,s.digits,2)

func _libero()->void:
    var y:=590.
    var hot:bool=not playing and not away and l._action("shirt18",Rect2(LEFT,y,WIDTH,85))
    var mine:=_mine(libero)
    var focus:=selected==-1
    s._rect(LEFT,y,WIDTH,85,Color("102f47"),8,PAPER if hot else LIME if focus or mine else DIVIDER,2)
    l.panel(LEFT+6,y+4,93,77,Color("2d6482"),19)
    _face(libero,LEFT+9,y+4,77.)
    s._txt("%02d"%Roster.number(libero),LEFT+106,y+40,41,SKY,l.italic)
    s._txt(Roster.player_name(libero),LEFT+166,y+26,23,PAPER,s.bold)
    s._txt("自由人",LEFT+166,y+57,19,SKY,s.bold)
    var note:="随副攻轮换"
    if cover>=0:note="%d 号位代防  ·  替 %02d 号"%[_zone(cover),Roster.number(_entry(cover))]
    elif not away and g.libero_rest:note="场下休息"
    elif serving and g.server%6 in [2,5]:note="副攻失去发球权后上场"
    else:note="下一球归队"
    s._txt(note,LEFT+271,y+26,21,PAPER,s.bold)
    if playing:
        _energy(libero,LEFT+271,y+58,125)
        var info:="主控" if mine else "在场" if cover>=0 else "场下"
        if not away and waiting:
            if cover>=0 and g.libero_rest:info="下球休息"
            elif cover<0 and not g.libero_rest and not (serving and g.server%6 in [2,5]):info="待上场"
        s._txt(info,LEFT+425,y+57,19,LIME if mine else GRAY,s.bold)
    else:
        var info:="副攻失去发球权后自动上场"
        if not away and g.active==cover and g.jersey!=18:info="先控制自由人，再随副攻回前排"
        s._txt(info,LEFT+271,y+58,19,GRAY,s.text_font)
    if playing and not away:
        s._button("libero_rest","自由人归队" if g.libero_rest else "自由人休息",LEFT+588,y+16,177,52,focus,false,21)
    elif not away:
        s._txt("主控" if mine else "选择主控",LEFT+747,y+43,21,LIME if mine or hot else SKY,s.bold,2)

func _bench()->void:
    s._txt("同位换人" if not away else "队员名单",RIGHT,142,30,PAPER,l.headline)
    s._txt("首发",RIGHT+240,143,22,GRAY,s.bold,1)
    s._txt("替补",RIGHT+562,143,22,GRAY,s.bold,1)
    for i in 6:
        var slot:int=Roster.ORDER[i]
        var starter:=_starter(slot)
        var sub:=_second(slot)
        var pending:=_pending(slot)
        var marked:=slot==selected
        var y:=185.+i*82.
        var bg:=Color("193849") if marked else Color("10253c")
        if pending:bg=Color("352c29")
        var accent:=ORANGE if pending else LIME if marked else GRAY
        s._rect(RIGHT,y,EDGE-RIGHT,76,bg,7,accent if marked or pending else DIVIDER,2 if marked else 1)
        if marked:s._rect(RIGHT+1,y+5,5,66,LIME,2)
        s._txt(Roster.job(starter),RIGHT+51,y+24,21,accent,s.bold,1)
        s._txt("%d 号位"%_zone(slot),RIGHT+51,y+53,18,GRAY,s.bold,1)
        s._rect(RIGHT+95,y+12,1,52,DIVIDER,0)
        _player(starter,RIGHT+99,y)
        _player(sub,RIGHT+455,y)
        if g.can_swap(slot):
            var code:="swap_"+str(slot)
            var hot:bool=l._action(code,Rect2(RIGHT+329,y+13,106,50))
            var fill:=PAPER if hot else ORANGE if pending else LIME if marked else Color("1e405a")
            s._rect(RIGHT+329,y+13,106,50,fill,7,Color.TRANSPARENT if pending or hot or marked else Color("407294"))
            var ink:=INK if hot or pending or marked else PAPER
            _arrows(RIGHT+342,y+38,ink)
            s._txt("撤回" if pending else "换人",RIGHT+399,y+37,21,ink,s.bold,1)
        else:_arrows(RIGHT+368,y+38,GRAY)

func _player(id:int,x:float,y:float)->void:
    var n:=Roster.number(id)
    var mine:=_mine(id)
    var hot:bool=not away and not playing and l._action("shirt"+str(n),Rect2(x,y+5,219,66))
    if hot or mine:
        s._rect(x,y+5,219,66,Color("1f425e") if hot else Color("2b453e"),5,SKY if hot else LIME,1)
    _face(id,x+2,y+7,61.)
    s._txt("%02d"%n,x+72,y+24,25,LIME if mine else SKY,l.jersey_font)
    s._txt(Roster.player_name(id),x+112,y+23,22,PAPER,s.bold)
    if playing:
        _energy(id,x+72,y+53,136.)
    else:
        s._txt("%d cm"%Roster.height_cm(id),x+72,y+53,19,GRAY,s.digits)
        if mine:
            s._txt("主控",x+208,y+52,18,LIME,s.bold,2)
        elif not away:
            l._value("Lv.%d"%g.growth.player_level(n),x+208,y+53,69,19,GRAY,s.digits,2)

func _arrows(x:float,y:float,c:Color)->void:
    for side in [-1.,1.]:
        var end:=Vector2(x+12.+side*11.,y-side*5.)
        s._line(end-Vector2(21.*side,0),end,c,2.5)
        s._line(end-Vector2(6.*side,6.*side),end,c,2.5)

func _stat(id:int,k:int)->int:
    return Roster.height_cm(id) if k==0 else Roster.rating(id,k-1)

func _compare()->void:
    var y:=701.
    s._rect(LEFT,y,EDGE-LEFT,122,Color("0e243b"),9,DIVIDER)
    if selected<0:
        s._txt("自由人轮换",LEFT+30,y+37,27,PAPER,s.bold)
        s._txt("场下每秒恢复 1.8 体力，暂停时不计时",LEFT+30,y+83,20,SKY,s.text_font)
        s._txt("副攻在 1 号位连续发球，失去发球权后由自由人替换。",LEFT+524,y+37,23,PAPER,s.bold)
        s._txt("轮到前排时副攻自动归队。自由人休息期间由副攻留在场上。",LEFT+524,y+82,21,GRAY,s.text_font)
        return
    var a:=_starter(selected)
    var b:=_second(selected)
    var heading:="%d 号位  /  %s"%[_zone(selected),Roster.job(a)]
    if selected==cover:heading+="   ·   自由人代防"
    if _pending(selected):heading+="   ·   已排队"
    s._txt(heading,LEFT+26,y+33,21,ORANGE if _pending(selected) else SKY,s.bold)
    s._txt("%02d  %s"%[Roster.number(a),Roster.player_name(a)],LEFT+26,y+79,25,PAPER,s.bold)
    _arrows(LEFT+183,y+80,SKY)
    s._txt("%02d  %s"%[Roster.number(b),Roster.player_name(b)],LEFT+239,y+79,25,PAPER,s.bold)
    for i in 5:
        var x:=LEFT+420.+i*213.
        s._rect(x,y+22,1,78,DIVIDER,0)
        var first:=_stat(a,i)
        var sub:=_stat(b,i)
        var diff:=sub-first
        s._txt(["身高 / cm","力量","速度","弹跳","控球"][i],x+106,y+33,20,GRAY,s.bold,1)
        var tint:=GREEN if diff>0 else RED if diff<0 else GRAY
        s._txt(str(first),x+63,y+79,26,PAPER,s.digits,2)
        var mid:=Vector2(x+80,y+80)
        s._line(mid+Vector2(-4,-7),mid+Vector2(3,0),GRAY,2.5)
        s._line(mid+Vector2(-4,7),mid+Vector2(3,0),GRAY,2.5)
        s._txt(str(sub),x+97,y+79,26,tint,s.digits)
        s._txt("%+d"%diff if diff!=0 else "=",x+193,y+79,22,tint,s.digits,2)

func _controls()->void:
    var hint:="点场上球员比较属性，点头像选主控。选中的替补会在开场时首发。"
    if playing:hint="点场上球员比较属性。换下主控后接管替补。"
    elif not away and g.jersey!=18 and g.roster.starters[g.active]!=Roster.home_id(g.jersey):
        hint="主控 %02d 号开场顶替 %02d 号，右侧保留已保存的名单。"%[g.jersey,Roster.number(g.roster.starters[g.active])]
    if away:hint="对方阵容仅供查看，选择场上球员可比较同位替补。"
    if g.pad.active:
        hint="选场上球员查看对比，选换人键调整阵容。" if not away else "对方阵容仅供查看。"
    if g.profile_unsaved:hint="阵容暂未保存，请检查本机存储空间。"
    s._txt(hint,LEFT+1,861,20,ORANGE if g.profile_unsaved else GRAY,s.text_font)
    var keys:="↑ ↓   选位       Enter   换人       Tab   切队       Esc   返回"
    if away:keys="↑ ↓   选位       Tab   切队       Esc   返回"
    if g.pad.active:keys="十字键   移动       A   确认       B   返回"
    s._txt(keys,EDGE-1,861,20,SKY,s.bold,2)
