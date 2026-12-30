extends RefCounted
## A call names the actual jerseys on court. Keep this read-only so a replay
## or UI refresh cannot commit another route or trigger the voice twice.
const BOARD:=Rect2(45,147,374,90)

func current(g)->Dictionary:
    if g.mode!="match" or g.phase!="live" or g.learning or g.focus or g.replaying or g.paused_play or g.pause_panel!="" or g.spike_meter.is_active():
        return {}
    return g.tactics.call_hud(g)

func render(o,g,play:Dictionary)->void:
    var receiver:bool=not g.autopilot and play.hitter==g.active
    var decoy:bool=not g.autopilot and play.decoy==g.active
    var tint:Color=o.YELLOW if receiver else o.CYAN
    var role:="你来打" if receiver else ("你掩护" if decoy else ("已出手" if play.stage=="flight" else "跑位"))
    var setter:int=g.athletes[play.setter].number()
    var hitter:int=g.athletes[play.hitter].number()
    var x:=BOARD.position.x
    var y:=BOARD.position.y
    var cam:Camera3D=g.view.camera
    if not cam.is_position_behind(g.ball.position):
        var margin:=clampf(84./maxf(.1,cam.position.distance_to(g.ball.position)),38.,152.)
        if BOARD.grow(margin).has_point(o._world(g.ball.position)):x=1360.-BOARD.size.x
    var pulse:=1.-smoothstep(.0,.24,play.age)
    o.lobby.panel(x,y,BOARD.size.x,BOARD.size.y,Color("041732f4"),12,Color(tint,.50+.40*pulse))
    o.lobby.panel(x,y+10,5,70,tint,2)
    for i in 5:
        var h:float=[5.,11.,7.,13.,5.][i]*(.83+.25*pulse)
        o._rect(x+19+i*5,y+26-h,3.,2.*h,tint,1.)
    o._txt("%02d 二传"%setter,x+53,y+26,22,o.WHITE,o.bold)
    if play.changed:
        o._txt("改传",x+165,y+26,20,Color("ffab65"),o.bold,1)
    else:
        var tip:=Vector2(x+177,y+26)
        o._line(tip-Vector2(25,0),tip,o.MUTED,3.)
        for side in [-1,1]:o._line(tip,tip+Vector2(-8,side*7),o.MUTED,3.)
    var rhythm:String=g.tactics.rhythm_label(g) if receiver else ""
    var call_name:String=rhythm if rhythm!="" else g.tactics.NAMES[play.route]
    o.lobby._value("%02d 号  %s"%[hitter,call_name],x+197,y+26,157,26,tint,o.bold,0)
    o.lobby.panel(x+17,y+49,82,31,tint,6)
    o._txt(role,x+58,y+64,20,o.INK,o.bold,1)
    o.lobby._value(play.reason,x+110,y+64,144,20,o.WHITE,o.bold,0)
    if play.decoy>=0 and not decoy:
        o._txt("%02d 号掩护"%g.athletes[play.decoy].number(),x+352,y+64,19,o.MUTED,o.bold,2)
