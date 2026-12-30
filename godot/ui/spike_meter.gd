extends RefCounted
## One player touch owns the reading until the next spike or expiry. A
## defender touching the ball later must not change these measurements.
const Air=preload("res://air.gd")
const CONTACT_SECONDS:=.010
const LIFETIME:=1.65
const WHITE:=Color("ffffff")
const INK:=Color("071530")
const WIDTH:=542.
const HEIGHT:=151.
const SEGMENTS:=26
const SHAKE_START_N:=650.
const SHAKE_MAX_N:=900.
const SHAKE_SECONDS:=.30

var speed_kmh:=.0
var force_n:=.0
var height_m:=.0
var lift:=.0
var elapsed:=LIFETIME
var strength:=.0
var technique:=""

func reset()->void:
    elapsed=LIFETIME
    speed_kmh=.0
    force_n=.0
    height_m=.0
    lift=.0
    strength=.0
    technique=""

func is_active()->bool:
    return elapsed<LIFETIME

func advance(seconds:float)->void:
    elapsed=minf(elapsed+seconds,LIFETIME)

static func estimate_force(incoming:Vector3,outgoing:Vector3)->float:
    # The solver applies an instantaneous impulse. Estimate the magnitude
    # of the mean force over a nominal 10 ms, using both velocity vectors.
    return Air.MASS*(outgoing-incoming).length()/CONTACT_SECONDS

func record(incoming:Vector3,outgoing:Vector3,action:String,contact_y:float=.0,feet:float=.0)->void:
    speed_kmh=outgoing.length()*3.6
    force_n=estimate_force(incoming,outgoing)
    # The court floor is y=0. Snapshot the ball centre at contact, before
    # the ball falls or the attacker lands.
    height_m=contact_y
    lift=feet
    strength=clampf(speed_kmh/(Air.BASE_SPEED*1.5*3.6),.0,1.)
    technique=action if action!="" else "扣球"
    elapsed=.0

func shake_offset()->Vector2:
    if force_n<=SHAKE_START_N or elapsed>=SHAKE_SECONDS:return Vector2.ZERO
    # A quick kick followed by a damped recoil in virtual canvas pixels.
    # Use the meter clock so a pause freezes the whole panel and its sparks.
    var load:=sqrt(clampf((force_n-SHAKE_START_N)/(SHAKE_MAX_N-SHAKE_START_N),.0,1.))
    var decay:=pow(1.-elapsed/SHAKE_SECONDS,1.5)
    var phase:=TAU*elapsed
    return Vector2(16.*sin(13.*phase+.35),-10.*cos(9.*phase-.35))*load*decay

func _plate()->Color:
    # Both the left face and the right edge darken continuously with speed.
    var d:=strength*strength
    if d<.50:return Color("087cb4").lerp(Color("153888"),d*2.)
    return Color("153888").lerp(Color("100824"),d*2.-1.)

func _accent()->Color:
    if speed_kmh>=108.:return Color("ffbc46")
    if speed_kmh>=90.:return Color("ffe854")
    if speed_kmh>=65.:return Color("77f8ff")
    return Color("c0faff")

func _sparks(o,pos:Vector2,accent:Color,alpha:float)->void:
    # Short tapered streaks shed from the trailing edge. Derive each path
    # from its index so drawing cannot consume the match RNG or flicker.
    var density:=strength*strength
    var count:=3+roundi(24.*density)
    for i in count:
        var seed_t:=fposmod(i*.618034,.999)
        var life:=.26+seed_t*.42
        var t:=(elapsed-.18*fposmod(i*.739,1.))/life
        # Cull the faint tail before sub-pixel triangles degenerate.
        if t<.0 or t>=.91:continue
        var y:=fposmod(i*.379+.12,1.)
        var head:=pos+Vector2(WIDTH-24.*y,7.+y*(HEIGHT-14.))
        var dir:=Vector2(1.,(y-.5)*.83-.07)
        head+=dir*(8.+(1.-pow(1.-t,2.))*(45.+density*129.)*(.55+.45*seed_t))
        var normal:=dir.orthogonal()*(1.-t)*(1.9+1.45*strength)
        var tail:=head-dir*(1.-t)*(.58+.42*seed_t)*(24.+46.*strength)
        var c:=accent.lerp(WHITE,.73 if i%3==0 else .0)
        var a:=alpha*(1.-t*t)
        if speed_kmh>=90.:
            o._line(tail,head,Color(accent,.15*a),7.)
        o.draw_polygon(PackedVector2Array([tail,head-normal,head+normal]),
            PackedColorArray([Color(c,.0),Color(c,a),Color(c,a)]))
    if speed_kmh<90.:return
    # Two expanding echoes behind a hard strike, a third at top speed.
    for i in (3 if speed_kmh>=108. else 2):
        var t:=(elapsed-.067*i)/.31
        if t>=.0 and t<1.:
            var r:=4.+15.*t
            o.lobby.panel(pos.x-r,pos.y-r,WIDTH+2.*r,HEIGHT+2.*r,
                Color.TRANSPARENT,24.,Color(accent,alpha*.63*(1.-t)))
    if speed_kmh>=108. and elapsed<.68:
        # An illuminated pair of chevrons follows the impulse.
        var u:=elapsed/.68
        for i in 2:
            var tip:=pos+Vector2(WIDTH+18.+23.*i+49.*u,HEIGHT*.5)
            var c:=Color(accent,alpha*(1.-u*u))
            for flip in [-1.,1.]:
                var edge:=tip+Vector2(-20.,flip*37.)
                o._line(edge,tip,Color(accent,.26*c.a),13.)
                o._line(edge,tip,c,6.)
                o._line(edge,tip,Color(WHITE,c.a*.82),2.)

func draw(o)->void:
    if not is_active():return
    var fade:=1.-smoothstep(1.32,LIFETIME,elapsed)
    var entry:=1.-pow(1.-minf(1.,elapsed/.11),3.)
    var shake:Vector2=shake_offset()*o.g.preferences.motion
    var x:=43.-42.*(1.-entry)-26.*(1.-fade)+shake.x
    var y:=(159. if not o.g.learning else 222.)+shake.y
    var pos:=Vector2(x,y)
    var accent:=_accent()
    var base:=_plate()
    var heat:=Color("ff602b") if speed_kmh>=108. else accent
    var alpha:=fade*(.54+.46*entry)
    if o.g.preferences.motion>0.:_sparks(o,pos,heat,alpha*o.g.preferences.motion)
    o.lobby.panel(x+1.,y+7.,WIDTH,HEIGHT,Color(INK,.42*alpha),24.)
    var corners:=PackedVector2Array([pos+Vector2(24,0),pos+Vector2(WIDTH,0),
        pos+Vector2(WIDTH-24.,HEIGHT),pos+Vector2(0,HEIGHT)])
    var side:=base.darkened(.38)
    o.draw_polygon(corners,PackedColorArray([Color(base,.98*alpha),Color(side,.98*alpha),
        Color(side,.98*alpha),Color(base,.98*alpha)]))
    corners.append(corners[0])
    o.draw_polyline(corners,Color(accent,.85*alpha),2.,true)
    o.lobby.panel(x,y,31,HEIGHT,Color(heat,alpha),24.)
    # The cut-away nameplate leaves the figures stationary during the sweep.
    o.lobby.panel(x+17.,y,151,36,Color(accent,alpha),7.)
    var bolt:=pos+Vector2(44,17)
    var icon:=PackedVector2Array([Vector2(-3,-11),Vector2(8,-11),Vector2(1,-2),
        Vector2(8,-2),Vector2(-7,13),Vector2(-2,3),Vector2(-9,3)])
    for i in icon.size():icon[i]+=bolt
    o.draw_colored_polygon(icon,Color(INK,alpha))
    o._txt(technique,x+108.,y+17.,21,Color(INK,alpha),o.lobby.headline,1)
    var with_feet:bool=lift>.0 and not o.g.learning
    var segments:=15 if with_feet else SEGMENTS
    if with_feet:
        o._txt("离地  %.2f m"%lift,x+451.,y+17.,21,Color(WHITE,alpha),o.bold,1)
    var fill:=strength*smoothstep(.0,.25,elapsed)*segments
    for i in segments:
        var lit:=clampf(fill-i,.0,1.)
        var tone:=accent.lerp(heat,float(i)/(segments-1))
        o.lobby.panel(x+179.+i*13.2,y+10.,12.,15.,Color(tone,alpha*(.19+.81*lit)),3.)
    var pulse:=1.-smoothstep(.0,.19,elapsed)
    var light:=Color(WHITE,alpha)
    var color:=Color(accent,alpha)
    for divider in [225.,375.]:
        o._line(pos+Vector2(divider,49),pos+Vector2(divider-14.,133),Color(WHITE,.32*alpha),1.7)
    o._txt("球速",x+40.,y+61.,21,color,o.bold)
    o._txt("估算力量",x+245.,y+61.,21,color,o.bold)
    o._txt("击球高度",x+394.,y+61.,21,color,o.bold)
    o._txt("%.1f"%speed_kmh,x+147.,y+103.,57+roundi(4.*pulse),light,o.lobby.italic,2)
    o._txt("km/h",x+159.,y+115.,20,color,o.digits)
    var newtons:=roundi(force_n)
    var force_size:=42 if newtons>=1000 else 53
    o._txt(str(newtons),x+321.,y+103.,force_size+roundi(3.*pulse),light,o.lobby.italic,2)
    o._txt("N",x+333.,y+114.,24,color,o.digits)
    o._txt("%.2f"%height_m,x+475.,y+103.,52+roundi(3.*pulse),light,o.lobby.italic,2)
    o._txt("m",x+488.,y+114.,24,color,o.digits)
    if speed_kmh>=65. and elapsed<.56:
        var lead:=clampf((elapsed-.06)/.5,.0,1.)
        var shine:=.88*alpha*sin(lead*PI)
        var path:=pos+Vector2(48.+lead*(WIDTH-83.),HEIGHT)
        o._line(path-Vector2(26,0),path+Vector2(11,0),Color(WHITE,shine),3.)
        if speed_kmh>=108.:
            o._line(path-Vector2(0,9),path+Vector2(0,9),Color(WHITE,shine),2.)
