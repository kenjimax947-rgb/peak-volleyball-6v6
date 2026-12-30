extends RefCounted
## Render the six bodies actually on court. Rotation zones are also the
## shortcuts, so the shirt shown here can be a substitute or a libero.
const ORDER=[4,3,2,5,6,1]
const MENU=[
    ["resume","继续比赛"],["roster","阵容换人"],["help","操作说明"],
    ["settings","设置"],["start","重新开始"],["back","返回大厅"],["exit","退出游戏"]
]
const HINT:=Rect2(1253,767,302,58)

func pause(o,g)->void:
    var pad:bool=g.pad.active
    var target:int=g.control.target(g)
    o._rect(131,118,389,664,Color("061832fc"),12,Color("395574"))
    o.lobby.panel(154,118,343,6,o.YELLOW,2)
    o._txt("比赛暂停",326,178,38,o.WHITE,o.lobby.headline,1)
    if g.pad.unplugged:
        o._txt("手柄断开，重连或按 Esc 继续",326,228,19,o.YELLOW,o.bold,1)
    else:
        o._txt("农林   %02d   –   %02d   客队"%[g.score[0],g.score[1]],326,228,23,o.CYAN,o.bold,1)
    for i in MENU.size():
        o._button(MENU[i][0],MENU[i][1],170,267+70*i,311,56,false,i==0,23)

    o._rect(542,118,927,664,Color("071b38fc"),12,Color("395574"))
    o.lobby.panel(566,118,880,6,o.CYAN,2)
    o._txt("切换操控球员",588,178,36,o.WHITE,o.lobby.headline)
    var guide:="十字键选人    A 接管并继续" if pad else "点击球员或按数字 1–6 选择号位，立即继续"
    o._txt(guide,1421,180,21,o.CYAN,o.bold,2)
    o._line(Vector2(588,242),Vector2(936,242),Color("87a8c8"),3.)
    o._line(Vector2(1074,242),Vector2(1420,242),Color("87a8c8"),3.)
    o._txt("球  网",1005,241,20,o.MUTED,o.bold,1)
    for i in ORDER.size():
        var zone:int=ORDER[i]
        _card(o,g,g.zone_player(0,zone),target,588.+(i%3)*284.,271. if i<3 else 477.)
    o._line(Vector2(588,678),Vector2(1421,678),Color("32536e"),1.5)
    var key:String=o._key("switch") if pad else o._key("switch")+" / 中键"
    o.lobby.panel(588,706,142,47,Color("173b62"),8)
    o._txt(key,659,729,22,o.YELLOW,o.bold,1)
    o._txt("比赛中快速切人",747,729,22,o.WHITE,o.bold)
    o._txt("阵容不变   ·   训练点归开场 %02d 号"%g.reward_jersey(),1420,729,21,o.MUTED,o.text_font,2)

func _card(o,g,p,target:int,x:float,y:float)->void:
    var action:="control_"+str(p.zone)
    var current:bool=p.uid==g.active
    var suggested:bool=p.uid==target and not current
    var hovered:bool=o.selected==action
    var ink:Color=o.YELLOW if current else (o.CYAN if suggested else o.MUTED)
    var bg:=Color("1150a4") if current else (Color("0b405a") if suggested else Color("102d50"))
    if hovered:bg=bg.lightened(.14)
    o.hitboxes[action]=Rect2(x,y,265,173)
    o._rect(x,y,265,173,bg,9,o.WHITE if hovered else (ink if current or suggested else Color("345279")),2)
    o._rect(x+15,y+14,40,34,Color("061831d6"),5)
    o._txt(str(p.zone),x+35,y+31,24,o.WHITE,o.digits,1)
    o._txt("前排" if p.zone in [4,3,2] else "后排",x+66,y+31,19,o.WHITE)
    if current or suggested:
        o.lobby.panel(x+122,y+14,129,34,ink,6)
        var tag:String="正在操控" if current else "推荐"+g.control.intent(g)
        o.lobby._value(tag,x+186,y+31,111,19,o.INK,o.bold)
    var libero:bool=p.shirt_id>=12
    o.draw_texture_rect(o.lobby.LIBERO if libero else o.lobby.SHIRT,Rect2(x+12,y+58,103,103),false)
    o._txt(str(p.number()),x+63,y+113,42,o.INK if libero else o.WHITE,o.lobby.jersey_font,1)
    o._txt(g.Roster.player_name(p.member_id),x+129,y+88,28,o.WHITE,o.bold)
    o._txt(g.Roster.job(p.member_id),x+129,y+128,22,ink,o.bold)

func hint(o,g)->void:
    var uid:int=g.control.target(g)
    if uid<0:return
    var camera:Camera3D=g.view.camera
    var aim:Vector3=g.view.pointer
    if aim!=Vector3.INF and not camera.is_position_behind(aim) and HINT.grow(80.).has_point(o._world(aim)):return
    var margin:=clampf(84./maxf(.1,camera.position.distance_to(g.ball.position)),38.,152.)
    if not camera.is_position_behind(g.ball.position) and HINT.grow(margin).has_point(o._world(g.ball.position)):return
    var x:=HINT.position.x
    var y:=HINT.position.y
    o.lobby.panel(x,y,HINT.size.x,HINT.size.y,Color("071b35ef"),10,Color("5285a5"))
    o.lobby.panel(x+16,y+10,76,38,o.CYAN,6)
    o._txt(o._key("switch"),x+54,y+29,21,o.INK,o.bold,1)
    var n:int=g.athletes[uid].number()
    var job:String=g.control.intent(g)
    var text:="切到 %02d 号"%n
    if job!="" and job!="切换":text+="  ·  "+job
    o.lobby._value(text,x+191,y+29,182,22,o.WHITE,o.bold)
