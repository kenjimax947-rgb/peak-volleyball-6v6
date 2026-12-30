extends RefCounted
## The landing forecast belongs to the wrist. This badge only shows the
## approach on our side, in the same court coordinates as the movement keys.
const ARRIVED:=.32
const PANEL:=Color("061d35ed")

func render(o,g,play:Dictionary={})->void:
    var p=g.human
    if not p or p.airborne or p.prep>=0. or g.phase not in ["ready","live"]:return
    var target:Vector3=g.approach_target()
    if not target.is_finite():return
    var delta:=Vector2(target.x-p.position.x,target.z-p.position.z)
    var gap:=delta.length()
    var near_target:=gap<=ARRIVED
    var dir:=delta.normalized()

    var keys:="站稳" if near_target else _keys(delta)
    var decoy:bool=not play.is_empty() and g.active==play.decoy
    if g.assist.enabled and not g.learning and not near_target and not g.assist.needs_run and not decoy:
        keys="助跑中" if g.assist.running else "左键"
    elif g.assist.normal and not g.learning and not near_target:
        keys="跟跑中" if p.guided_step else "松开方向键"
    if g.pad.active:keys=g.pad.hint(keys)
    var lane:String=g.approach_name()
    if decoy:lane="掩护跑位"
    elif not play.is_empty() and g.active!=play.hitter:return
    _route(o,p.position,target)
    var detail:=lane if near_target else lane+"   %.1f m"%gap
    var letter_width:float=maxf(68.,o.bold.get_string_size(keys,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+24.)
    var width:float=letter_width+o.bold.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+44.
    if not near_target:width+=36.
    var cam:Camera3D=g.view.camera
    var point:Vector2=Vector2.INF if cam.is_position_behind(target) else o._world(target)
    var attached:=Rect2(40,333,1520,336).has_point(point)
    var anchor:=Vector2(800.+410.*dir.x,561.+56.*dir.y)
    if near_target:anchor=Vector2(800.,597.)
    elif attached:
        anchor=point-Vector2(0,76)
        if not play.is_empty() and g.third_person:
            # Leave the setter and middle visible as the runner cuts inside.
            anchor.x+=(width*.5+65.)*(-1. if point.x<800. else 1.)
            anchor.y=point.y-49.
        anchor.x=clampf(anchor.x,36.+width*.5,1564.-width*.5)
        if anchor.y<353.:anchor.x=minf(anchor.x,1354.-width*.5)
    # In first person, the set can descend directly through the label.
    # Use a side anchor rather than masking either the ball or its halo.
    if g.ball and not cam.is_position_behind(g.ball.position):
        var ball:Vector2=o._world(g.ball.position)
        var margin:=clampf(84./maxf(.1,cam.position.distance_to(g.ball.position)),48.,152.)
        if absf(ball.x-anchor.x)<width*.5+margin and absf(ball.y-anchor.y)<30.+margin:
            anchor=Vector2(315. if ball.x>=800. else 1285.,570.)
            attached=false
    if attached and not near_target:
        var end:=point-Vector2(0,8)
        o._line(anchor,end,o.INK,6.)
        o._line(anchor,end,o.CYAN,3.)
        o.draw_circle(end,5.,o.CYAN)
    var x:=anchor.x-width*.5
    var y:=anchor.y
    o._rect(x,y-29,width,58,PANEL,9,o.CYAN,2 if not g.approach_pending() else 1)
    x+=10.
    if not near_target:
        _arrow(o,Vector2(x+17.,y),dir,13.)
        x+=36.
    o._rect(x,y-19,letter_width,38,o.CYAN,5)
    o._txt(keys,x+letter_width*.5,y,23,o.INK,o.bold,1)
    o._txt(detail,x+letter_width+15,y,22,o.WHITE,o.bold)

func _keys(delta:Vector2)->String:
    var keys:=""
    if absf(delta.y)>.18:keys="W" if delta.y<0. else "S"
    if absf(delta.x)>.18:keys+=(" + " if keys!="" else "")+("A" if delta.x<0. else "D")
    return keys

func _arrow(o,center:Vector2,dir:Vector2,r:float)->void:
    var side:=Vector2(-dir.y,dir.x)*r*.63
    o._line(center-dir*r,center,o.CYAN,r*.32)
    o.draw_colored_polygon(PackedVector2Array([center+dir*r,center+side,center-side]),o.CYAN)

func _route(o,player:Vector3,target:Vector3)->void:
    var start:Vector2=o._map_pos(player)
    var end:Vector2=o._map_pos(target)
    var dir:=start.direction_to(end)
    var gap:=start.distance_to(end)
    if gap>22.:
        o._line(start+dir*9.,end-dir*10.,o.INK,5.)
        o._line(start+dir*9.,end-dir*10.,o.CYAN,2.)
        if gap>39.:_arrow(o,end-dir*17.,dir,6.)
    o.draw_arc(end,9.,0,TAU,32,o.INK,4.,true)
    o.draw_arc(end,9.,0,TAU,32,o.CYAN,2.5,true)
