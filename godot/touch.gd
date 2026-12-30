extends RefCounted
## Continuous sphere sweeps on the posed hands, forearms and chest. Both
## centres move during the tick. The simulation always keeps the real ball
## position, including after a glancing touch or a missed arm swing.
const Air=preload("res://air.gd")
const RADII=[.053,.046,.029,.053,.049,.038,.053,.046,.029,.053,.049,.038,.103,.174,.155,.146]
const PARTS={
    "spike":[6,7,8,11],"tip":[6,7,8],"serve":[6,7,8],
    "dig":[0,1,2,3,4,5,6,7,8,9,10,11],
    "dive":[0,1,2,3,4,5,6,7,8,9,10,11],
    "block":[0,1,2,3,4,5,6,7,8,9,10,11],"set":[0,1,2,6,7,8],
    "body":[12,13,14,15]
}

static func sweep(rel:Vector3,travel:Vector3,radius:float)->float:
    var dist:=rel.length_squared()-radius*radius
    if dist<=0.:return 0.
    var into:=rel.dot(travel)
    var span:=travel.length_squared()
    if into>=0. or span<.000000001:return INF
    var discriminant:=into*into-span*dist
    if discriminant<0.:return INF
    var fraction:=(-into-sqrt(discriminant))/span
    return fraction if fraction<=1. else INF

static func probe(p,old:Vector3,now:Vector3,dt:float,kind:String)->Dictionary:
    var best:=INF
    var number:=-1
    var normal:=Vector3.ZERO
    var v:=Vector3.ZERO
    var gap:=0.
    # Give the moving palm and fingers some width between sample centres.
    # Keep serves, body collisions and the forearms at their actual radii.
    var padding:=.0
    if kind not in ["body","serve"] and p.get("human"):
        padding=.036 if p.get("manual_timing") else .016
        if kind in ["spike","tip"] and not p.get("manual_timing"):
            padding*=smoothstep(.02,.26,p.attack.strain)
    for j in PARTS[kind]:
        var hand:Vector3=p.prev[j]
        var step:Vector3=p.joints_now[j]-hand
        var d:=old-hand
        var delta:=now-old-step
        var r:float=Air.R+RADII[j]
        if j%6<3:r+=padding
        var t:=sweep(d,delta,r)
        if t>=best:continue
        var axis:=d+delta*t
        # If the active strike window opens during an overlap, reject a
        # departing surface before comparing it to other candidate fingers.
        if kind in ["spike","tip"] and axis.dot(delta)>=0.:continue
        if axis.dot(delta)>.0001 and d.length()>.92*r:continue
        best=t
        number=j
        normal=axis.normalized()
        v=(step/maxf(dt,.0001)).limit_length(24.)
        gap=axis.length()-r
    if number<0:return {}
    var hit:={"time":best,"part":number,"normal":normal,"hv":v,"gap":gap,"kind":kind,"id":p.uid}
    if kind in ["spike","tip"]:
        # The last forearm sample can brush the ball but cannot deliver
        # the same hit as an open palm. The live speed and preview both
        # use the effort the player committed to at the start of the swing.
        hit.stretch=maxf(p.attack.strain,.94 if number==11 else .0)
    return hit

static func striking_impulse(incoming:Vector3,normal:Vector3,palm:Vector3,effective_mass:float,restitution:float,friction:float)->Vector3:
    # Solve relative normal velocity against a moving hand, then bound the
    # shear impulse by Coulomb friction. Units: N s. A separating hand
    # transfers no momentum, even during the centre of an animation.
    var approach:Vector3=palm-incoming
    var closing:float=approach.dot(normal)
    if closing<=.0:return Vector3.ZERO
    var reduced_mass:=Air.MASS*effective_mass/(Air.MASS+effective_mass)
    var jn:=reduced_mass*(1.+restitution)*closing
    var slip:=approach-normal*closing
    var jt:Vector3=(slip*reduced_mass).limit_length(friction*jn)
    return normal*jn+jt

# A high, clean approach can drive the ball fast. An off-net or back-row
# attack trades a little pace for wrist roll to clear the tape. Nothing in
# the solver steers toward a point on the floor or alters an existing flight.
static func drive_speed(quality:float,style:String,depth:float)->float:
    var roll:=smoothstep(1.64,3.34,depth)
    var base:=lerpf(13.7,26.55-2.82*roll,quality)
    if style=="power":base+=(4.89-3.42*roll)*quality
    elif style=="cut":base-=1.56
    return base

static func shot(direction:Vector3,elevation:float,style:String,incoming:Vector3,body_v:Vector3,hit:Dictionary,quality:float,pace:float=0.,depth:float=1.,drive_scale:float=1.,height:float=2.88)->Array:
    # The arm supplies extra wrist speed during the accelerated strike.
    # Contact geometry and the measured motion bias the intended palm plane.
    var h:=Air.horizontal(direction).normalized()
    var right:=h.cross(Vector3.UP).normalized()
    var normal:Vector3=hit.get("normal",h)
    var hand:Vector3=hit.get("hv",h*5.8)
    var tip:=style=="tip"
    var power:=style=="power"
    var side_cut:=style=="cut"
    var flat:=style=="drive"
    var roll:=style=="roll"
    var lateral:=clampf(normal.dot(right),-.85,.85)
    var touch:=clampf((hand.dot(h)-8.8)*.144,-1.,1.)
    var stretch:float=hit.get("stretch",.0)
    var speed:=drive_speed(quality,style,depth)*drive_scale
    var angle:=elevation+.035*(normal.y-.045)-.017*touch
    speed+=.84*touch+.265*Air.horizontal(body_v).length()
    # Match a faster swing with a more closed wrist. The HUD uses exactly
    # the same angular response; mouse deflection remains continuous.
    var deep:=smoothstep(1.04,3.38,depth)
    if not tip and pace<=0.:
        # Neutral wrist pitch should still aim into court from 6 m up.
        # The mouse offset remains additive, including in the forecast.
        angle-=atan2(maxf(.0,height-3.19),6.04+.73*depth)
        var snap:=.068+(.032 if power else -.014 if side_cut else 0.)
        angle-=lerpf(snap,.009 if not power else .025,deep)*quality*(1.-stretch)
        # At the top of a tight set the heel of the palm can turn over
        # the ball. Only use the angular room above the tape. Keep the
        # mouse term additive so a player can still go long or hit the net.
        var gap:=maxf(.27,depth/maxf(.16,absf(h.z)))
        var room:=atan2(height-2.656-11.7*pow(gap/maxf(8.,speed),2.),gap)
        var fold:=clampf(room-.249,.0,.539)
        var drive:=smoothstep(.46,.817,quality)*(1.-.43*stretch)
        var close:=1.-smoothstep(.97,1.43,gap)
        angle-=fold*drive*close*(1. if power else .53 if side_cut else .39)
        if power:speed+=minf(1.94,fold*4.9)*drive*close
        angle=maxf(-1.49,angle)
    if tip:
        speed=6.15+quality*1.12
        angle=.206+elevation*.44
    elif flat:
        # Meet the set early with the palm behind the ball. The flatter
        # face is useful down the line, but can carry long off the pipe.
        # A hard flat wrist that works on the tape sends an off-net
        # approach a couple of metres long. Use the longer flight to
        # turn the palm over, leaving the player's aiming offset intact.
        var pin:=1.-smoothstep(.77,1.53,depth)
        angle+=(.011+.108*pin-.016*deep)*(1.-.44*stretch)
        speed*=1.038-.055*deep
    elif roll:
        # Keep a full arm action but brush the top of the ball with a
        # yielding palm. Off-net approaches need lift and more reach.
        speed=(6.76+1.19*quality+4.94*deep)*minf(1.12,drive_scale)
        # A roll from an off-net set needs a higher hand than a dribble
        # right over the tape. Ease back into the pipe release farther out.
        var middle:=smoothstep(.64,1.43,depth)*(1.-smoothstep(1.62,3.16,depth))
        # The late brush carries less kinetic energy than a drive. A
        # stretched hand should send a higher arc instead of collapsing
        # the speed of an already soft hit twice.
        angle=.035+.66*elevation+.231*deep+.23*middle+.046*normal.y
        angle+=.157*stretch+.088*smoothstep(3.33,4.06,depth)
        angle-=atan2(maxf(.0,height-3.35),9.62+depth)
    if pace>0. and not tip:speed=minf(speed,pace)
    speed*=1.-stretch*(.23 if tip or roll else .38+.16*stretch)
    var axis:Vector3=(h*cos(angle)+Vector3.UP*sin(angle)+right*lateral*((.125 if tip else .085)+.166*stretch)).normalized()
    var moving_mass:=1.24 if tip else 2.08+quality*1.06
    var bounce:=.195 if tip else (.323 if power else .265)
    if roll:
        moving_mass=1.77
        bounce=.16
    var efficiency:float=(1.+bounce)*moving_mass/(moving_mass+Air.MASS)
    var palm:Vector3=axis*(speed/efficiency)+Air.horizontal(body_v)*.147
    var transverse:=hand-axis*hand.dot(axis)
    palm+=transverse*(.023 if not tip else .032)
    var impulse:=striking_impulse(incoming,axis,palm,moving_mass,bounce,.80 if tip else .638)
    var out:Vector3=incoming+impulse/Air.MASS
    var rotation:=32.+quality*8.2+hand.length()*.246+8.35*deep
    if power:rotation+=6.25
    if flat:rotation*=lerpf(.78,.98,smoothstep(.8,2.4,depth))
    if roll:rotation=41.+13.*quality
    var spin:Vector3=-right*(5.5 if tip else rotation)
    spin.y+=lateral*6.+(29. if side_cut else 0.)
    spin+=h*hand.dot(right)*.33
    spin*=1.-.37*stretch
    return [out.limit_length(minf(Air.MAX_SPEED,Air.BASE_SPEED*drive_scale)),spin.limit_length(Air.MAX_SPIN)]

static func quality(p,hit:Dictionary)->float:
    var edge:float=absf(p.reach.x)*.73+absf(p.reach.z)*.36
    var dt:float=absf(p.swing-.003)
    var timing:float=clampf(1.-dt*dt*23.,.29,1.) if hit.kind!="block" else .9
    var contact_factor:=.96 if hit.part%6==2 else 1.
    if hit.kind in ["spike","tip"]:
        edge=minf(.42,edge*.50+absf(p.reach.y)*.38)
        contact_factor*=1.-.26*float(hit.get("stretch",0.))
    var q:=clampf((timing-edge)*contact_factor,.25,1.)
    if hit.kind in ["dig","dive","set"]:
        q=clampf(lerpf(q,1.,p.base_control),.25,1.)
        q=lerpf(q,1.,p.ball_control)
    return q
