extends RefCounted
## The cursor reads the same time remaining as the assisted hand. It
## cannot choose the shot or change the clock. Visible during a deliberate
## airborne hold, with a short confirmation once the player lets go.
const BG=Color("061930f2")
const COLOR=[Color("56e1ff"),Color("e4fc46"),Color("ffb078")]
const SHORT=["抢点平打","高点压腕","收力轻打"]
const NOTES=["追后场","往下压","落网前"]

func render(o,g)->bool:
    if not g.assist.enabled or g.learning or g.replaying or g.paused_play:return false
    var s=g.assist.swing
    if not g.human.airborne or g.human.contact_used or g.human.blocking:return false
    var active:int=s.choice(g)
    if active<0:return false
    var lead:float=s.cursor(g)
    var lock:bool=s.chosen>=0
    if not lock and lead>s.START+.018:return false
    # Keep the timing strip still even as the yellow landing marker
    # crosses the middle of the screen during an airborne change of aim.
    var x:=872.
    var y:=695.
    var w:=580.
    var accent:Color=COLOR[active]
    var key:String=s.release_key()
    var alt:="B" if s.source=="pad" else "右键"
    var hint:String=g.cpu.wall_label(g)
    var route:String=g.tactics.rhythm_label(g) if g.mode=="match" else g.approach_name()
    var context:String=(route+"   " if route!="" else "")+hint
    if context=="":context=NOTES[active]
    var mode:String="已选  "+SHORT[active] if lock else "松开"+key+"   ·   "+NOTES[active]
    if lock and g.human.action=="":context=alt+" 改吊"
    if g.preferences.guide==0:
        if not lock:o._backed(SHORT[active],x+290.,760.,23,accent)
        return true
    o._rect(x,y,w,117,BG,10,Color("658297"),1.)
    o._rect(x+1,y+14,5,24,accent,2)
    o._txt(mode,x+21,y+25,23,accent,o.bold)
    o.lobby._value(context,x+w-19,y+25,290,20,o.WHITE,o.bold,2)
    var left:=x+17.
    var span:=w-34.
    var times:=[s.START,s.FLAT,s.TOP,s.LAST]
    var length:float=s.START-s.LAST
    for k in 3:
        var from:float=left+(s.START-times[k])/length*span
        var wid:float=(times[k]-times[k+1])/length*span
        var lit:bool=k==active
        o._rect(from+2,y+48,wid-4,43,accent if lit else Color("203956"),5)
        o._txt(SHORT[k],from+wid*.5,y+69,22,o.INK if lit else Color("d3e1f3"),o.bold,1)
    if not lock:
        var t:=clampf((s.START-lead)/length,.0,1.)
        var at:=left+span*t
        o._rect(left,y+99,span,5,Color("3a5269"),2)
        if t>.01:o._rect(left,y+99,span*t,5,accent,2)
        o._line(Vector2(at,y+96),Vector2(at,y+109),o.WHITE,4.)
        o.draw_colored_polygon(PackedVector2Array([Vector2(at-7,y+41),Vector2(at+7,y+41),Vector2(at,y+51)]),o.WHITE)
    else:
        o._rect(left,y+99,span,4,accent,2)
    return true
