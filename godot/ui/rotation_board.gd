extends RefCounted
## A read-only scouting board. Use the same coordinates, slot assignments
## and release lanes as the live 5-1, including the pending team sheet.
const Roster=preload("res://roster.gd")
const Reception=preload("res://reception.gd")
const WHITE=Color("f3faff")
const SILVER=Color("aec6de")
const SKY=Color("6ce5ff")
const GOLD=Color("e4ff4b")
const MINT=Color("74f5bf")
const INK=Color("061425")
const LINE=Color("28516b")
const DEEP=Color("0c253c")
const WIDTH=706.
const DEPTH=552.
const CORNER=Vector2(77.,242.)
var b
var s
var g
var rotation:int
var lineup:=[]
var relief:int
var replaced:int
var resting:bool

func _project(p:Vector3)->Vector2:
    return CORNER+Vector2((4.5+p.x)*WIDTH/9.,p.z*DEPTH/9.)

func _id(slot:int)->int:
    if not b.playing:return b._entry(slot)
    return g.roster.starters[slot+b.offset]

func _order()->void:
    relief=Reception.back_middle(rotation)
    replaced=_id(relief)
    resting=b.playing and not b.away and g.libero_rest
    var first:=[]
    var second:=[]
    for slot in 6:
        var id:int=b.libero if slot==relief and not resting else _id(slot)
        var zone:=Reception.zone_of(slot,rotation)
        var origin:Vector3=g.reception.spot(zone,rotation,true)
        var moved:=Reception.route(slot,zone)
        var color:Color=MINT if slot==relief and not resting else SKY if slot==relief or slot in Reception.OUTSIDES else GOLD if slot==1 else WHITE
        var entry:={"slot":slot,"zone":zone,"id":id,"pos":_project(origin),"after":moved,"tint":color}
        if slot in Reception.OUTSIDES or slot==relief:first.append(entry)
        else:second.append(entry)
    first.sort_custom(func(a,c):return a.pos.x<c.pos.x)
    second.sort_custom(func(a,c):return (0 if a.slot==1 else 2 if a.slot==4 else 1)<(0 if c.slot==1 else 2 if c.slot==4 else 1))
    lineup=first+second

func _court()->void:
    s._rect(53,218,755,606,Color("0a3047"),10,LINE)
    s._rect(CORNER.x,CORNER.y,WIDTH,DEPTH,Color("11556a"),1)
    s._rect(CORNER.x,CORNER.y,WIDTH,DEPTH/3.,Color("1c6c78"),0)
    for lane in 3:
        var x:=CORNER.x+WIDTH*(lane+.5)/3.
        s._rect(x-WIDTH/6.+7.,CORNER.y+DEPTH*.467,WIDTH/3.-14.,DEPTH*.49,Color("70eff910"),8)
        s._txt(["左区","中区","右区"][lane],x,CORNER.y+DEPTH*.946,22,Color("9adee7"),s.bold,1)
    s._rect(CORNER.x,CORNER.y,WIDTH,DEPTH,Color.TRANSPARENT,1,Color("88d7e3"),3)
    s._line(Vector2(77,426),Vector2(783,426),Color("b6eafa"),2.5)
    s._rect(68,238,724,7,WHITE,1)
    for x in [77.,783.]:
        s._rect(x-3,222,6,9,Color("ff7355"),1)
        s._rect(x-3,231,6,9,WHITE,1)
    s._txt("球 网",430,219,19,SILVER,s.bold,1)
    for p in lineup:
        if p.after==Vector3.INF:continue
        var start:Vector2=p.pos
        var end:=_project(p.after)
        var length:=start.distance_to(end)
        if length<58.:continue
        var n:=start.direction_to(end)
        var c:Color=GOLD if p.slot==1 else Color(WHITE,.64)
        for k in range(36,int(length)-12,16):
            s._line(start+n*k,start+n*(k+9.),c,3.)
        s._line(end,end-n.rotated(.62)*14.,c,3.)
        s._line(end,end-n.rotated(-.62)*14.,c,3.)
    for p in lineup:
        var at:Vector2=p.pos
        s.draw_circle(at+Vector2(1,5),31.,Color("02142fab"),true,-1,true)
        s.draw_circle(at,31.,INK,true,-1,true)
        s.draw_circle(at,27.,p.tint,true,-1,true)
        s._txt("%02d"%Roster.number(p.id),at.x,at.y,31,INK,s.digits,1)
    s._txt("虚线为发球出手后的跑动方向，接球队员优先处理来球。",56,857,20,SILVER,s.bold)

func _assignments()->void:
    var current:bool=rotation==(int(g.rotations[b.team]) if b.playing else 0)
    var top:="当前轮" if b.playing else "开场轮"
    if not current:top="预览轮"
    s._txt("二传在 %d 号位"%Reception.zone_of(1,rotation),860,243,35,WHITE,b.l.headline)
    s._txt(top+"    /    5–1 轮转",1545,245,22,SKY,s.bold,2)
    for i in 6:
        var p:Dictionary=lineup[i]
        var y:=287.+i*76.
        s._rect(859,y,687,69,Color("10334a") if i<3 else DEEP,7)
        s._rect(859,y+8,4,53,p.tint,2)
        b._face(p.id,880,y+3,61)
        s._txt("%02d"%Roster.number(p.id),959,y+34,32,p.tint,b.l.italic)
        s._txt(Roster.player_name(p.id),1024,y+34,24,WHITE,s.bold)
        s._txt(Roster.job(p.id),1129,y+34,21,SILVER,s.bold)
        s._txt("%d 号位"%p.zone,1242,y+34,21,WHITE,s.bold)
        var text:String=["一传  ·  左区","一传  ·  中区","一传  ·  右区","组织进攻","中间快攻","右翼准备"][i]
        if i==3 and p.zone in Reception.BACK:text="插上二传"
        if i==5 and p.zone in Reception.BACK:text="后排接应"
        s._txt(text,1518,y+34,22,p.tint,s.bold,2)
    var status:="%02d 号自由人代防 %02d 号副攻"%[Roster.number(b.libero),Roster.number(replaced)]
    if resting:status="自由人休息，%02d 号副攻接一传"%Roster.number(replaced)
    s._rect(859,757,687,66,Color("153743"),7,LINE)
    s._txt(status,882,789,24,MINT,s.bold)
    s._txt("%d 号位"%Reception.zone_of(relief,rotation),1519,789,24,WHITE,s.bold,2)
    s._txt("十字键 选轮    A 确认    B 返回换人" if g.pad.active else "←  →   切轮       Tab   切队       Esc   返回换人",1545,857,20,SKY,s.bold,2)

func render(board)->void:
    b=board
    s=b.s
    g=b.g
    rotation=g.roster_rotation
    _order()
    for i in 6:
        var label:="%02d    二传 %d 号位"%[i+1,Reception.zone_of(1,i)]
        s._button("formation_"+str(i),label,54.+251*i,125,236,63,false,i==rotation,23)
    _court()
    _assignments()
