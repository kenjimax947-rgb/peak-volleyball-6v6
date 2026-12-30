extends MeshInstance3D
## One reusable, depth-tested mesh for pressure waves and short streaks.
## All coordinates are in court metres. Time can be the live or replay clock.
const GOLD=Color("ff931c")
const GOLD_TIP=Color("fff9c7")
const ICE=Color("02bfff")
const ICE_TIP=Color("dcffff")
var active:Array[Dictionary]=[]
var _mesh:=ImmediateMesh.new()
var _ink:=StandardMaterial3D.new()

func _ready()->void:
    mesh=_mesh
    _ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    _ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    _ink.vertex_color_use_as_albedo=true
    _ink.vertex_color_is_srgb=true
    _ink.cull_mode=BaseMaterial3D.CULL_DISABLED
    _ink.render_priority=2
    cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    visible=false

func add(fx:Dictionary,when:float)->void:
    var b:=fx.duplicate()
    b.when=when
    b.life=(.445 if fx.ground else .255 if fx.cue=="hammer" else .205)*lerpf(.78,1.,fx.force)
    if active.size()>=5:active.pop_front()
    active.append(b)

func reset()->void:
    active.clear()
    visible=false
    _mesh.clear_surfaces()

func _pt(p:Vector3,c:Color,a:float)->void:
    _mesh.surface_set_color(Color(c,a))
    _mesh.surface_add_vertex(p)

func _wave(center:Vector3,u:Vector3,v:Vector3,r:float,w:float,c:Color,a:float,shift:float,split:bool)->void:
    for k in 42:
        if split and (k%14 in [5,6,11]):continue
        var t:=float(k)*TAU/42.+shift
        var p:=u*cos(t)+v*sin(t)
        var q:=u*cos(t+TAU/42.)+v*sin(t+TAU/42.)
        var left:=center+p*r
        var right:=center+q*r
        var base:=center+p*(r-w)
        var end:=center+q*(r-w)
        var dim:=a*(.64 if split and k%14 in [4,7,10,12] else 1.)
        _pt(base,c,.0)
        _pt(left,c,dim)
        _pt(right,c,dim)
        _pt(base,c,.0)
        _pt(right,c,dim)
        _pt(end,c,.0)

func _ray(pos:Vector3,dir:Vector3,side:Vector3,line:Color,tip:Color,a:float)->void:
    var middle:=pos+dir*.31
    var front:=pos+dir
    _pt(pos,line,.0)
    _pt(middle+side,line,a*.83)
    _pt(front,tip,a*.36)
    _pt(middle+side,line,a*.83)
    _pt(pos,line,.0)
    _pt(middle-side,tip,a)
    _pt(middle-side,tip,a)
    _pt(front,tip,a*.36)
    _pt(middle+side,line,a*.83)

# An open-centred flash. Its inner edge moves out faster than the surrounding
# pressure front so the leather is exposed throughout the follow-through.
func _flash(center:Vector3,u:Vector3,v:Vector3,t:float,power:float,c:Color,tip:Color,alpha:float,heavy:bool)->void:
    if t>=1.:return
    var count:=12 if heavy else 8
    var inner:=.115+.17*t
    var reach:=(.21+.43*power)*(.68+.32*sin(t*PI))
    var light:=alpha*(1.-smoothstep(.14,1.,t))
    for i in count:
        var theta:=TAU*i/count+.26+.081*sin(i*2.17)
        var ray:=u*cos(theta)+v*sin(theta)
        var side:=v*cos(theta)-u*sin(theta)
        var size:=reach*(1. if i%2==0 else .48)
        var pos:=center+ray*inner
        _ray(pos,ray*size,side*size*.19,c,tip,light*.77)
        _ray(pos,ray*size*.81,side*size*.067,tip,Color.WHITE,light)

func draw_at(now:float,camera:Camera3D)->void:
    if active.is_empty():return
    for i in range(active.size()-1,-1,-1):
        var ev:Dictionary=active[i]
        if now-ev.when>=ev.life or now<ev.when:active.remove_at(i)
    _mesh.clear_surfaces()
    visible=not active.is_empty()
    if not visible:return
    _mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_ink)
    for ev in active:
        var age:float=now-ev.when
        var t:float=age/ev.life
        var floor_hit:bool=ev.ground
        var c:Color=(Color("0089fd") if ev.blue else Color("ff510c")) if floor_hit else (ICE if ev.blue else GOLD)
        var tip:=ICE_TIP if ev.blue else GOLD_TIP
        var center:Vector3=ev.at
        var view:=center.direction_to(camera.global_position)
        var n:Vector3=Vector3.UP if floor_hit else ev.v.normalized()
        if n.length_squared()<.5:n=Vector3.UP
        if floor_hit:center.y=.034
        else:
            # Keep a readable ellipse from the end line and the sideline.
            if view.dot(n)<0.:view=-view
            n=n.lerp(view,.29).normalized()
            center+=ev.v.normalized()*.102*t
        var u:=n.cross(Vector3.UP if absf(n.y)<.94 else Vector3.RIGHT).normalized()
        var v:=n.cross(u)
        var heavy:bool=ev.cue=="hammer"
        var power:float=ev.force
        if heavy:power=.53+.47*power
        elif ev.cue=="smash":power=.19+.68*power
        elif ev.cue=="spike":power=.10+.65*power
        var space:=smoothstep(.33,1.85,camera.global_position.distance_to(center))
        var fade:float=(1.-smoothstep(.13,1.,t))*(.49+.51*power)*lerpf(.51,1.,space)
        var spread:float=1.-pow(1.-t,2.75)
        var r:=.134+spread*(.74+.97*power if floor_hit else (.28+.46*power)*lerpf(.63,1.,space))
        var width:=minf(r*.66,(.29 if floor_hit else .081+.041*power)*(1.-.55*t))
        if floor_hit:
            var rim:=Color("004da2") if ev.blue else Color("b53503")
            _wave(center,u,v,r+.027,width*1.14,rim,fade*.88,t*.42,true)
            _wave(center,u,v,r*.49,width*.97,c,fade*.61,-t,false)
            _flash(center,u,v,age/.128,power,c,tip,fade,power>.58)
            # Low skidding spray carries the direction of the incoming ball.
            var skid:=Vector3(ev.v.x,0.,ev.v.z).normalized()
            if skid.length_squared()>.5:
                for i in range(-4,5):
                    var dir:=skid.rotated(n,i*.31)
                    var size:float=(.29+.58*power)*(1.-t)*(.78+.22*cos(i*3.))
                    _ray(center+dir*r*.57,dir*size,n.cross(dir)*size*.059,c,tip,fade)
        else:
            _flash(center,u,v,age/(.102 if heavy else .075),power*lerpf(.39,1.,space),c,tip,fade,heavy)
            if heavy or ev.cue=="smash":
                # A smaller collar races down the exit axis, then tears apart.
                var front:=center+n*(.105+spread*(.38+.59*power))
                _wave(front,u,v,r*.62,width*.69,c,fade*.82,-t,true)
                _wave(front,u,v,r*.62,width*.18,tip,fade,-t,true)
                if heavy:
                    _wave(center,u,v,r*1.22,width*.38,tip,fade*.74,-t*.54,true)
        _wave(center,u,v,r,width,c,fade*.93,t*.42,true)
        _wave(center,u,v,r+.003,width*(.31 if floor_hit else .21),tip,fade,t*.42,true)
        if floor_hit:
            _wave(center,u,v,r*.74,width*.42,tip,fade*.72,-.25*t,false)
        elif power>.62:
            _wave(center-n*.062,u,v,r*.76,width*.39,tip,fade*.65,-t,true)
        # Seeded angular spacing, no reads from the match RNG. Dirt and
        # light streaks are visual-only and cannot change the next set.
        var count:=24 if floor_hit or heavy else 16
        for k in count:
            var f:=fposmod(k*.618034+.303,1.)
            var theta:=TAU*k/count+.174*sin(k*3.12+.53)
            var radial:=u*cos(theta)+v*sin(theta)
            var factor:=.52+.63*f
            var at:=center
            var velocity:=radial
            var length_m:float
            if floor_hit:
                var launch:=radial*(1.83+3.06*f)+n*(1.03+3.48*f)
                at+=launch*age+Vector3.DOWN*6.75*age*age+radial*.115
                if at.y<.026:continue
                velocity=(launch+Vector3.DOWN*13.5*age).normalized()
                length_m=(.21+.37*f)*(1.-t)
            else:
                velocity=(radial+n*(.1+.98*f)).normalized()
                at+=velocity*(.123+spread*factor*(.22+.237*power))
                length_m=(.13+.46*power*factor)*(1.-t)*lerpf(.65,1.,space)
            var side:=velocity.cross(view).normalized()
            var thickness:float=(.011+.013*f)*(.78+.22*power)*(1.-.61*t)
            _ray(at,velocity*length_m,side*thickness*(1.77 if floor_hit else .85 if ev.blue else 1.),c,tip,fade)
    _mesh.surface_end()
