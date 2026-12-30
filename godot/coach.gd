extends RefCounted
## Tactical decisions only. A planned receiver is a suggestion; a different
## player's moving arms can always get to the ball first.
const Air=preload("res://air.gd")
const Athlete=preload("res://athlete.gd")
const Touch=preload("res://touch.gd")
var routes=preload("res://attack_routes.gd").new()
var rival=preload("res://rival_plan.gd").new()
var _wall_read=preload("res://wall_read.gd").new()
var duty:=""
var prepares_attack:=false
var receiver:=-1
var predicted:=Vector3.ZERO
var stance:=Vector3.ZERO
var arrival:=0.
var floor_hit:=Vector3.ZERO
var wall:Array=[]
var support:={}
var assignments:={}
var history:Array[Vector3]=[]
var other_history:Array[Vector3]=[]
var lanes:=[[],[]]
var think_after:=.0
var pass_target:=-1
var serve_count:=0
var strike_target:=Vector3.ZERO
var wall_at:=.0
var line_height:=INF
var steep_hits:={}
var set_release:=Vector3.ZERO
var held_action:=""
var tour_rank:=-1.
var tactic:=0

func skill(g,team:int)->float:
    if tour_rank<0.:return float(g.difficulty)
    return tour_rank if team==1 else 1.

func approach_lift(p,now:float)->float:
    # A full plant on a high front set. Extra height is an initial leg
    # impulse, committed at take-off and never revised in the air.
    if duty!="spike" or p.uid!=receiver:return .0
    var plant:=1.-smoothstep(.064,.22,absf((arrival-now)-.466-p.hang_extra))
    var extension:=clampf(predicted.y-p.contact_height(2.899),.0,.138)
    return plant*extension*(1.-smoothstep(.6,1.55,Air.horizontal(p.position-stance).length()))

func reset()->void:
    tour_rank=-1.
    tactic=0
    history.clear()
    other_history.clear()
    steep_hits.clear()
    lanes=[[],[]]
    serve_count=0
    rival.reset()
    _wall_read.reset()
    routes.reset()
    clear_play()

func clear_play()->void:
    _wall_read.clear()
    duty=""
    prepares_attack=false
    receiver=-1
    arrival=0.
    predicted=Vector3.ZERO
    wall=[]
    wall_at=-1.
    line_height=INF
    support.clear()
    assignments.clear()
    pass_target=-1

func players(g,team:int)->Array:
    return g.athletes.slice(team*6,team*6+6)

func setter(g,team:int,exclude:int)->int:
    var best:=-INF
    var chosen:=team*6+1
    for p in players(g,team):
        if p.uid==exclude:continue
        var value:=0.
        if p.shirt_id in [1,7]:value=3.76 if p.human else 2.65
        elif p.shirt_id%6==4:value=.52
        value-=.37*absf(p.position.z)+.08*absf(p.position.x)
        if p.airborne or p.action=="dive":value-=2.3
        if value>best:
            best=value
            chosen=p.uid
    return chosen

func hitter(g,team:int,exclude:int)->int:
    var best:=-INF
    var chosen:=-1
    for p in players(g,team):
        if p.uid==exclude or p.shirt_id in [12,13]:continue
        var front:bool=p.zone in [2,3,4]
        var value:float=.72 if front else -.8
        if p.action=="dive":value-=3.
        if p.shirt_id%6 in [0,3,4]:value+=.3
        if p.human:
            value+=6. if g.requested_runner(team)==p.uid else (1.2 if front else .3)
        var spot:Vector3=routes.spot(p,false)
        var room:=6.
        for blocker in players(g,1-team):
            if blocker.zone in [2,3,4]:
                room=minf(room,absf(spot.x-blocker.position.x)+.34*absf(blocker.position.z))
        value+=.43*room+g.rng.randf_range(.0,1.42)
        if g.athletes[exclude].human:
            # A setter looking left or right can lead an attacker on that wing.
            var lane:float=-sin(g.shot_yaw)
            value+=lane*spot.x*1.27
            if absf(lane)<.16:value+=.31*(1.-minf(1.,absf(spot.x)/3.))
        if value>best:
            best=value
            chosen=p.uid
    return chosen

func set_target(_g,p,practice:bool=false)->Vector3:
    return routes.contact(p,practice)

func pass_ball(g,p,to,q:float)->Array:
    var side:float=p.side
    var target:=Vector3(clampf(to.position.x*.53+g.ball.position.x*.22+.42*side,-2.53,2.53),2.04*to.model.scale.y,side*(1.406+1.12*(1.-q)))
    if to.human:
        target.x=clampf(to.position.x+to.velocity.x*.1,-3.91,3.91)
        if g.mode=="match" and to.shirt_id%6==1 and to.shirt_id<12:
            # Give the setter space for a front quick and a real back set.
            target.x=lerpf(target.x,.93*side,.57+.32*q)
    var err:float=(1.-q)*.96+(.043 if not p.human else .081)
    if tour_rank>=0. and p.team==1:err*=1.28-.29*tour_rank
    target.x+=g.rng.randf_range(-err,err)
    target.z+=g.rng.randf_range(-err,err)
    if p.human:
        target.x=clampf(target.x-sin(g.shot_yaw)*1.45,-4.28,4.28)
        target.z+=side*minf(1.2,absf(p.velocity.z)*.12)*(1.-q)
    var t:=maxf(1.085+.047*Air.horizontal(target-g.ball.position).length(),Air.horizontal(target-to.position).length()/6.2+.57)
    var spin:=Vector3(2.1*side,.65,-1.2)
    var v:=Air.pass_speed(g.ball.position,target,t,spin)
    v+=Air.horizontal(p.velocity)*(.036+.13*(1.-q))
    return [v,spin]

func set_ball(g,p,to,q:float)->Array:
    # Hitters must meet the set at the called lane. The passes have height,
    # timing and error from the setter, even if an attacker runs the wrong way.
    var target:=set_target(g,to)
    var scatter:float=((1.-q)*.31+.041)*p.set_scatter
    if tour_rank>=0. and p.team==1:scatter*=1.32-.31*tour_rank
    if p.human:
        target.x+=sin(-g.shot_yaw)*.31
        target.z+=p.side*clampf(g.shot_pitch+.156,-.28,.28)
    target.x+=g.rng.randf_range(-scatter,scatter)
    target.z+=g.rng.randf_range(-scatter,scatter)
    var distance:=Air.horizontal(target-g.ball.position).length()
    var duration:float=routes.duration(routes.lane(to),distance,q)+to.hang_extra
    var spin:=Vector3(-2.33*p.side,1.42,.92)
    set_release=target
    return [Air.pass_speed(g.ball.position,target,duration,spin)+Air.horizontal(p.velocity)*.031*p.set_scatter,spin]

func service_target(g,p)->Vector3:
    serve_count+=1
    if g.mode in ["receive","dive","rush"]:
        if g.gentle_serve and g.attempts<6:
            var width:float=.78+.204*g.attempts
            return Vector3(g.rng.randf_range(-width,width),Air.R,g.rng.randf_range(5.2,6.84))
        var x:float=g.rng.randf_range(-2.73,2.73)
        if g.mode!="receive":x=g.rng.randf_range(1.87,3.47)*(1 if g.attempts%2 else -1)
        return Vector3(x,Air.R,g.rng.randf_range(4.,7.8))
    if not g.networked and not g.autopilot and p.team==1 and g.human.zone not in [2,3,4] and serve_count%2==0:
        return Vector3(clampf(g.human.position.x+g.rng.randf_range(-1.48,1.48),-4.12,4.12),Air.R,g.rng.randf_range(5.2,8.37))
    return Vector3(g.rng.randf_range(-3.77,3.77),Air.R,-p.side*g.rng.randf_range(4.92,8.52))

func open_lane(g,p,tip:bool,swing:bool=true)->Vector3:
    var best:=-INF
    var chosen:=Vector3.ZERO
    var style:float=g.rng.randf()
    var scouting:bool=swing and not tip and rival.enabled(g)
    var finish:=smoothstep(8.,16.,float(g.touch_total)) if scouting else .0
    if scouting:style=rival.preference(tactic if p.team==1 else 0,style)
    elif p.team==1 and not tip and style<.46:
        match tactic:
            1:style=.43 # cross-court
            2:style=.18 # down the line
            4:style=.65 # deep court
    var skill_level:=skill(g,p.team)
    var spike_side:float=signf(g.ball.position.x)
    if absf(g.ball.position.x)<.6:spike_side=1. if g.rng.randf()>.5 else -1.
    for k in 5+roundi(skill_level*4):
        var x:float=g.rng.randf_range(-4.17,4.17)
        var depth:float=g.rng.randf_range(1.68,3.36) if tip else g.rng.randf_range(4.14,8.27)
        if not tip and k%3!=0:
            if style<.27:
                x=spike_side*g.rng.randf_range(2.83,4.16)
            elif style<.57:
                x=-spike_side*g.rng.randf_range(2.58,4.18)
                depth=g.rng.randf_range(3.72,7.68)
            elif style<.77:
                depth=g.rng.randf_range(6.87,8.37)
        # A front attacker can also take the sharp angle, if the hands
        # and the blocker leave a lane. The flight is still solved below.
        var tight:bool=not tip and g.mode=="match" and absf(g.ball.position.z)<.89 and g.ball.position.y>2.987 and k%4==1
        if tight:
            depth=clampf(absf(g.ball.position.z)*5.76+.21,2.69,4.55)
            x=clampf(g.ball.position.x+(1. if k==1 else -1.)*(.79+.85*style),-4.03,4.03)
        var at:=Vector3(x,Air.R,-p.side*depth)
        var space:=INF
        var block_penalty:=0.
        for opponent in players(g,1-p.team):
            var future:Vector3=opponent.position+Air.horizontal(opponent.velocity)*.152
            space=minf(space,Air.horizontal(at-future).length())
            if opponent.uid in wall:
                var portion:float=absf(g.ball.position.z)/(absf(g.ball.position.z)+absf(at.z))
                var net_x:float=lerpf(g.ball.position.x,at.x,portion)
                block_penalty+=maxf(.0,.87-absf(net_x-opponent.position.x))*(.75+.39*skill_level)
        var stale:=0.
        for prev in lanes[p.team]:
            stale=maxf(stale,1.-smoothstep(.4,2.66,at.distance_to(prev)))
        var reward:=.39 if (k%3!=0 and style<.77 and not tip) else .0
        if scouting:
            reward=rival.shot_bonus(style,spike_side,at,tight,space)
            # After multiple exchanges, attack an exposed sharp angle
            # more decisively. The same block and wrist error still apply.
            if tight and space>1.13:reward+=.79*finish
        elif tight and space>.88:reward+=.42+.19*skill_level
        var score:float=minf(space,1.97)-block_penalty-stale*.74+reward+g.rng.randf_range(-.34,.34)
        if score>best:
            chosen=at
            best=score
    lanes[p.team].append(chosen)
    if lanes[p.team].size()>3:lanes[p.team].pop_front()
    return chosen

func attack(g,p,q:float,tip:bool,hit:Dictionary)->Array:
    var target:=open_lane(g,p,tip)
    var pipe:bool=not tip and g.tactics.in_flight(g) and g.tactics.used==g.tactics.PIPE and g.tactics.hitter==p.uid
    if pipe:
        # From behind the attack line a steep aim at the empty short court
        # goes into the tape. Choose the deeper part of the same channel.
        target.x=clampf(target.x,-3.63,3.63)
        target.z=-p.side*clampf(absf(target.z),6.79,7.74)
    if g.mode=="block":target=Vector3(-g.ball.position.x*.23,.105,6.58)
    var delta:Vector3=Air.horizontal(target-g.ball.position)
    var d:=delta.length()
    var depth:=absf(g.ball.position.z)
    var skill_level:=skill(g,p.team)
    var style:="tip" if tip else ("power" if skill_level>1.4 and q>1.18-.2*skill_level else "")
    # Read the available clearance. No correction is made after impact and
    # rushed low contacts can land in the mesh or sail past the line.
    var speed:float=Touch.drive_speed(q,style,depth)*p.power_factor()
    # Easy opponents take some pace off; a well-set ace can swing freely.
    if p.team==1:
        if tour_rank>=0.:speed*=.72+.14*tour_rank
        elif g.difficulty==0:speed*=.82
    if g.mode=="block":speed=minf(speed,21.)
    if pipe:speed=minf(speed,17.84+1.12*(d-10.1))
    var time:=maxf(d/maxf(5.,speed)*1.077,.193)
    var elevation:=atan2(-g.ball.position.y+.105+8.63*time*time,d)
    var nt:=depth/speed
    var near:bool=depth<.93 and g.ball.position.y>2.98 and g.mode=="match"
    var path_to_net:=depth/maxf(.25,absf(delta.normalized().z)) if near else depth
    var min_angle:=atan2((2.662 if near else 2.59)-g.ball.position.y+8.54*nt*nt,maxf(.24,path_to_net))
    if pipe:
        # Compute the clearance at the planned pace, including the extra
        # diagonal travel to the tape, before applying real wrist error.
        var distance_to_net:=depth/maxf(.25,absf(delta.normalized().z))
        var over:=atan2(2.676-g.ball.position.y+8.63*pow(1.036*distance_to_net/speed,2.),distance_to_net)
        elevation=maxf(elevation,over)
    elif near and not tip:
        elevation=maxf(elevation,min_angle+.004)
    elif elevation<min_angle and not tip:
        speed=clampf(sqrt(maxf(1.,(d-depth)*d*6.1/(2.59+min_angle*depth))),8.55,speed)
        elevation=maxf(elevation,min_angle+.003)
    var error:float=(.023-.008*skill_level)+.035*(1.-q)
    var dir:=delta.normalized().rotated(Vector3.UP,g.rng.randf_range(-error,error))
    # Prepare the wrist for an oncoming ball. The same impact solver runs
    # for both teams. No velocity components are replaced after contact.
    var prepare:float=clampf(-g.ball.linear_velocity.y*.078/maxf(speed,6.),-.072,.09) if not tip else .0
    var tilt:float=elevation+prepare+g.rng.randf_range(-error,error)
    return Touch.shot(dir,tilt,style,g.ball.linear_velocity,p.velocity,hit,q,speed,depth,p.power_factor(),g.ball.position.y)

func free_ball(g,p,_q:float)->Array:
    var at:=open_lane(g,p,false,false)
    var w:=Vector3(-8.*p.side,1.2,.22)
    return [Air.pass_speed(g.ball.position,at,1.73,w),w]

func rebound(g,v:Vector3,w:Vector3)->void:
    var fall:=Air.path(g.ball.position,v,w)
    var team:=0 if fall.p.z>0 else 1
    if team==g.last_team and g.touches>=3:
        clear_play()
        return
    observe(g,v,w,"dig",-1,team)

func _choose_receiver(g,team:int,foot:Vector3,time:float)->int:
    if g.mode in ["receive","rush","dive"] and team==0:return g.active
    var chosen:=-1
    var best:=INF
    for p in players(g,team):
        if p.uid==g.last_touch and g.last_kind!="block":continue
        var vector:Vector3=Air.horizontal(foot-p.position)
        var speed:float=6.27 if p.human else 5.64+.62*skill(g,team)
        speed*=p.speed_factor()
        var cost:=vector.length()/speed
        cost-=clampf(vector.normalized().dot(p.velocity)*.01,-.06,.06)
        if p.shirt_id in [12,13]:cost-=.073
        if p.shirt_id in [1,7]:cost+=.091
        if g.mode=="match" and g.last_kind=="serve" and team!=g.last_team and not g.learning:
            cost+=g.reception.pass_cost(p,vector.length(),time)
        # Let a nearby passer take the first ball when the player is the
        # designated setter. A ball right at the setter is still theirs.
        if p.human and p.shirt_id in [1,7] and g.mode=="match":
            if vector.length()>.88:cost+=.12
        elif p.human and cost<time+.17:cost-=.139
        if p.airborne or p.action=="dive":cost+=.37
        if cost<best:
            best=cost
            chosen=p.uid
    return chosen

func observe(g,v:Vector3,w:Vector3,task:String,who:int=-1,team_override:int=-1)->void:
    clear_play()
    var drop:=Air.path(g.ball.position,v,w)
    floor_hit=drop.p
    if team_override<0:
        rival.note(g,drop)
        _wall_read.observe(g,drop)
    var team:int=team_override if team_override>=0 else (g.athletes[who].team if who>=0 else 1-g.last_team)
    var side:float=1. if team==0 else -1.
    var height:float={"dig":1.018,"set":2.04,"spike":2.887}[task]
    if task=="set" and who>=0:height*=g.athletes[who].model.scale.y
    # A forearm or dive on the second touch can set up an attack too.
    if task=="spike" and who>=0:
        height=maxf(set_release.y,2.61)
    var crossing:=Air.path(g.ball.position,v,w,height)
    if task=="spike" and g.tactics.meet_on_rise(g,who):
        # A first-tempo hitter meets the rising branch, not the subsequent
        # descending crossing predicted for high sets.
        crossing.t=g.tactics.duration
        crossing.p=Air.position_after(g.ball.position,v,w,crossing.t)
    var foot:Vector3=crossing.p
    foot.y=0
    foot.z+=side*(.577 if task=="dig" else (.267 if task=="set" else .41))
    if task=="spike":foot.x-=side*.25
    if who<0:who=_choose_receiver(g,team,foot,crossing.t)
    if who<0:return
    var p=g.athletes[who]
    # A ricochet off a teammate can use up our first touch. The next
    # forearm pass or pancake is then a set, even if the ball is too low
    # for an overhead pass. Open the lanes before that player contacts it.
    prepares_attack=task=="set" or (g.mode=="match" and task=="dig" and g.last_team==team and g.touches==1 and not g.last_crossed)
    var distance:float=Air.horizontal(foot-p.position).length()
    if task=="dig" and ((team==0 and g.mode in ["dive","rush"]) or distance>maxf(1.08,(crossing.t-.174)*(5.6+skill(g,team)*.47)*p.speed_factor())):
        var low:=Air.path(g.ball.position,v,w,.302)
        var chase:=Air.horizontal(low.p-p.position)
        if chase.length()>.91 or g.mode in ["dive","rush"]:
            crossing=low
            task="dive"
            foot=Air.horizontal(low.p)-chase.normalized()*1.19
    if prepares_attack:routes.plan(g,team,who,crossing.p)
    duty=task
    receiver=who
    predicted=crossing.p
    stance=foot
    if team==1 and tour_rank>=0. and task in ["dig","set"]:
        # Less experienced teams misread the contact point. They still have
        # the same arm reach and can recover with a well-timed platform.
        var read_level:=tour_rank
        if task=="dig" and g.last_kind=="serve" and g.last_team==0 and tour_rank<1. and rival.enabled(g):
            # Even an opening opponent practises its serve-receive shape.
            # At stage one, reduce the lateral estimate error from ±84 to
            # ±47 cm. No extra pace, reach or accuracy against a live spike.
            read_level=lerpf(.72,1.,tour_rank)
        var margin:float=(.84 if task=="dig" else .43)*pow(1.-.5*read_level,1.28)
        stance.x+=g.rng.randf_range(-margin,margin)
        stance.z+=g.rng.randf_range(-margin,margin)*.43
    arrival=g.clock+crossing.t
    held_action=task
    if task=="spike" and not p.human:
        var open_front:=INF
        for d in players(g,1-team):
            open_front=minf(open_front,Air.horizontal(Vector3(predicted.x*.54,0,-side*2.26)-d.position).length())
        var near:bool=absf(predicted.z)<1.79
        var chance:=.38 if open_front>1.5 else .105
        if rival.enabled(g):
            if team==1 and tactic==3:chance+=.27
            else:chance*=.78
            chance*=1.-.33*smoothstep(8.,16.,float(g.touch_total))
        elif team==1 and tactic==3:chance+=.23
        if g.mode not in ["block","set"] and near and g.rng.randf()<chance:held_action="tip"
    think_after=g.clock+minf(.099+rng_delay(g,p),crossing.t*.32)
    var scouting:bool=team==0 and rival.enabled(g) and (prepares_attack or task=="spike")
    var pressure:float=rival.commitment(skill(g,1),tactic) if scouting else .0
    var peeled:=-1
    if task=="spike" and (g.mode!="set" or g.set_defense and not g.learning) and (g.mode!="spike" or g.training_defense and not g.learning):
        var defense:=skill(g,1-team)
        var distances:=[]
        for b in players(g,1-team):
            if b.zone not in [2,3,4]:continue
            var cost:float=absf(b.position.x-predicted.x)+absf(b.position.z)*.41
            if b.human:cost-=.35
            distances.append([cost,b.uid])
        distances.sort()
        if g.mode=="block":wall=[g.active]
        else:
            if not distances.is_empty():wall.append(distances[0][1])
            var coverage:=2.4+1.62*defense if team==0 and tour_rank>=0. else 5.23
            if distances.size()>1 and (defense>.38 or absf(predicted.z)<1.) and distances[1][0]<coverage:
                # On repeated short shots a second blocker peels off the
                # net. A full swing can now beat a lone pair of hands.
                if pressure>0. and rival.press=="short":peeled=distances[1][1]
                else:wall.append(distances[1][1])
        wall_at=arrival+clampf(absf(predicted.z)/15.,.047,.211)
        var lane:float=predicted.x*(1.-.067*absf(predicted.z))
        var shots:=history if team==0 else other_history
        if scouting:lane+=rival.shift_block(predicted,pressure)
        elif not shots.is_empty():lane+=clampf(shots[-1].x-lane,-2.,2.)*.058*defense
        var tall_pin:bool=predicted.y>3.3 and absf(predicted.z)<1.52 and absf(lane)>1.79
        if tall_pin and g.mode=="match":
            line_height=_read_drive(p,defense)
        for k in wall.size():
            var single:=.078 if absf(predicted.x)>.21 else .047
            # The inside blocker takes cross-court. The outside blocker
            # shades the line, leaving a seam if the middle arrives late.
            var off:=single if wall.size()==1 else (.294 if k==0 else -.465)
            if tall_pin:
                # Keep the nearest pin blocker on the line. The second
                # player closes inwards, without crossing through a partner.
                off=.042 if k==0 else .64
            # Move the pair together. Crossing the middle while shading
            # the read must not make the two blockers swap jobs.
            if (predicted.x if scouting else lane)>.0:off=-off
            assignments[wall[k]]=Vector3(clampf(lane+off,-4.35,4.35),0,-.318*side)
        _wall_read.plan(g,distances,defense)
    if g.mode=="match" and g.last_kind=="spike" and g.last_touch>=0 and drop.cross:
        _remember_drive(g.athletes[g.last_touch],g.ball.position,drop.net)
    if g.last_kind in ["spike","tip","serve"] and (g.last_team==0 or g.networked):
        var recent:=history if g.last_team==0 else other_history
        recent.append(floor_hit)
        if recent.size()>5:recent.pop_front()
    for p2 in g.athletes:
        if p2.uid==who or p2.uid in wall:continue
        var base:Vector3=g.POSITIONS[p2.zone-1]*p2.side
        if p2.zone in [2,3,4]:
            base.z=p2.side*(1.26 if p2.team==team and task=="set" else 2.65)
            base.x+=clampf((predicted.x-base.x)*.1,-.45,.45)
        else:
            base.z=p2.side*(6.36+.16*p2.zone)
            if task=="spike" and p2.team!=team:
                base.x+=clampf(predicted.x*.13,-.42,.42)
                var seen:=history if p2.team==1 else other_history
                if not scouting and skill(g,p2.team)>.42 and seen.size()>1:
                    var hot:=Vector3.ZERO
                    var n:=0
                    for spot in seen:
                        if absf(base.x-spot.x)<2.43 and spot.z*p2.side>.7:
                            hot+=spot
                            n+=1
                    if n>0:
                        base=base.lerp(Air.horizontal(hot/n),.18+.135*skill(g,p2.team))
                if p2.zone==6:base.z-=p2.side*.46
                if p2.zone==5 and predicted.x*p2.side<-.98:base.z-=p2.side*.92
                if p2.zone==1 and predicted.x*p2.side>.98:base.z-=p2.side*.92
        if p2.shirt_id in [1,7] and p2.team==team and task in ["dig","dive"]:
            base=Vector3(.94*p2.side+.136*predicted.x,0,1.73*p2.side)
        if prepares_attack and p2.team==team and routes.feet.has(p2.uid):
            # Make the approach begin on the first pass. Leave a final step
            # behind the called lane, before the setter picks the hitter.
            base=routes.feet[p2.uid]+Vector3(0,0,.78*p2.side)
        if p2.team==team and Air.horizontal(base-stance).length()<1.1:
            base.x+=1.12 if base.x>=stance.x else -1.12
        if task=="spike" and team==g.tactics.team and g.last_touch==g.tactics.setter and g.tactics.pass_id>=0 and g.tactics.route==g.tactics.PIPE and p2.team==team and p2.zone in [2,3,4]:
            # Keep the centre clear on a pipe. Cover the block from each
            # side instead of retreating into the path of the back-row swing.
            base.x=clampf(base.x,-3.9,3.9)
            if absf(base.x-predicted.x)<1.54:base.x=predicted.x+(-1.58 if p2.position.x<predicted.x else 1.58)
            base.z=1.36*side
        if pressure>0. and p2.team==1:
            base=rival.cover(base,p2.zone,pressure,p2.uid==peeled)
        support[p2.uid]=_wall_read.cover(p2.uid,base)

func wall_label(g)->String:
    return _wall_read.label(g)

func _remember_drive(p,at:Vector3,net:Vector3)->void:
    # Keep two previous tight swings per actual athlete. Incoming set height
    # and this visible downward angle are all the next block can use.
    var depth:=absf(at.z)
    if at.y<3.3 or depth<.28 or depth>1.52 or net.y<2.48:return
    var shots:Array=steep_hits.get(p.member_id,[])
    shots.push_front(Vector2(at.y,clampf((at.y-net.y)/depth,.15,6.)))
    if shots.size()>2:shots.pop_back()
    steep_hits[p.member_id]=shots

func _read_drive(p,defense:float)->float:
    var shots:Array=steep_hits.get(p.member_id,[])
    if shots.is_empty() or absf(shots[0].x-predicted.y)>.68:return INF
    var slope:float=shots[0].y
    if shots.size()==2 and absf(shots[1].x-predicted.y)<.68:
        slope=lerpf(slope,shots[1].y,.22)
    var anticipation:=lerpf(.928,1.04,clampf(defense*.5,.0,1.))
    return maxf(2.72,predicted.y-slope*absf(predicted.z)*anticipation)

func block_height(p)->float:
    # Read height and depth at release. Estimate where a drive to the far
    # court will cross, before the attacker has chosen a direction or pace.
    if duty!="spike" or receiver<0 or p.team==int(receiver>=6):return INF
    var depth:=absf(predicted.z)
    var rise:=maxf(.0,predicted.y-3.)
    var reach:=predicted.y-minf(.36,.225*depth)-rise*depth/(depth+5.74)
    # Split a double block vertically as well. The middle guards the
    # steeper crosscourt swing, the first blocker takes the high line.
    # An unassigned front-row player pressing R can read this same set.
    # Only the designated pair split coverage or anticipate a repeat.
    if p.uid not in wall:return maxf(2.64,reach)
    if p.uid==wall[0] and is_finite(line_height):
        reach=line_height
    elif p.uid!=wall[0] and (not is_finite(line_height) or line_height>reach-.33):
        reach-=minf(.74,rise*.17)
    return maxf(2.64,reach)

func block_lead(p)->float:
    var rise:float=p.block_power(block_height(p))
    return maxf(.458,Athlete.JUMP_PREP+sqrt(2.*rise/Air.GRAVITY))

func call_block(g)->void:
    # Calling the block takes the attacker's hitting lane. A partner who
    # still has their feet down closes either the line or the cross, on
    # their current side. Do not race through each other to swap jobs.
    if g.mode!="match" or g.active not in wall or g.human.zone not in [2,3,4]:return
    var contact_x:=predicted.x*(1.-.047*minf(2.6,absf(predicted.z)))
    contact_x=clampf(contact_x,-4.19,4.19)
    var side:float=g.human.side
    var take:=Vector3(contact_x,0.,.301*side)
    for id in wall:
        if id==g.active:continue
        var partner=g.athletes[id]
        if partner.airborne or partner.prep>=0.:
            # An already airborne partner owns their existing lane.
            if absf(partner.position.x-take.x)<.39 and partner.position.z*side<.68:
                take.x=partner.position.x+(.54 if g.human.position.x>partner.position.x else -.54)
            continue
        var sign_x:=1. if partner.position.x>g.human.position.x else -1.
        if absf(contact_x+sign_x*.66)>4.45:sign_x=-signf(contact_x)
        assignments[id]=Vector3(contact_x+sign_x*.66,.0,.346*side)
    assignments[g.active]=take

func rng_delay(g,p)->float:
    if tour_rank>=0. and p.team==1:
        return g.rng.randf_range(.0,.039)+.122-.073*tour_rank
    return g.rng.randf_range(.0,.039)+(.064-.041*g.difficulty if p.team==1 and not g.networked else .018)

func _drive(p,dest:Vector3,pace:float)->void:
    var to:=Air.horizontal(dest-p.position)
    var delta:=to.length()
    pace*=p.speed_factor()
    p.speed_limit=pace
    p.move_dir=to.normalized()*minf(1.,minf(11.8*delta,sqrt(57.*delta))/pace)

func tick(g,_dt:float)->void:
    var left:float=arrival-g.clock
    for p in g.athletes:
        if p.human or not p.visible:continue
        p.facing=0. if p.team==0 else PI
        p.move_dir=Vector3.ZERO
        if g.phase!="live":continue
        if g.mode=="spike" and p.uid==g.server:
            var to_pin:=Air.horizontal(routes.drill_foot-p.position)
            p.facing=atan2(-to_pin.x,-to_pin.z)
            if to_pin.length()<1.25:p.move_dir=-to_pin.normalized()*.39
            continue
        if g.mode=="spike" and not g.training_defense and g.last_team==0 and g.touches>=3:continue
        if g.training_reset>0. or (g.mode=="set" and g.tactics.completed):continue
        var to_ball:Vector3=g.ball.position-p.position
        p.head_pitch=clampf(atan2(to_ball.y-1.65,maxf(.1,Air.horizontal(to_ball).length())),-.3,.55)
        if p.uid==receiver and left>-.27:
            if p.contact_used and p.uid==g.last_touch:continue
            if g.clock>=think_after and not p.airborne:
                var travel:=stance
                if duty=="spike" and left<.64+p.hang_extra:
                    travel-=Air.horizontal(p.velocity)*.083
                var pace:float=5.28+1.02*tour_rank if tour_rank>=0. else 6.28+.41*g.difficulty
                _drive(p,travel,pace if p.team==1 else 6.68)
            if duty=="spike" and left<=.470+p.hang_extra and left>.27+p.hang_extra and not p.airborne and p.prep<0.:
                p.jump(false,false,approach_lift(p,g.clock))
            var act:=held_action
            if duty=="dive":
                # Even a libero must read the strike before committing to
                # the floor. A defender already in the lane can still dig.
                if g.last_kind=="spike" and g.clock<think_after:continue
                var chase:=Air.horizontal(predicted-p.position)
                p.facing=atan2(-chase.x,-chase.z)
            if act!="" and left<=Athlete.SWING_START[act] and left>-.071 and p.free_to_act():
                var target:Vector3=predicted
                if p.airborne:target-=p.velocity*maxf(.0,left)+Air.FLOOR*left*left*.5
                elif act=="set" and g.mode=="match" and left>0.:
                    # A setter chasing a wide first pass is still braking
                    # when the hands rise. Include the remaining plant step
                    # once, then keep the arm motion locked through contact.
                    var step:=Air.horizontal(stance-p.position)
                    var closing:float=maxf(.0,step.normalized().dot(p.velocity))
                    var until_stop:=minf(left,closing/33.)
                    var carry:=until_stop*(closing-16.5*until_stop)
                    target-=step.limit_length(carry)
                if p.start_move(act,target):held_action=""
        elif p.uid in wall:
            if g.clock>think_after:_drive(p,assignments[p.uid],6.47+.26*skill(g,p.team))
            var gap:=Air.horizontal(assignments[p.uid]-p.position).length()
            var lead:=block_lead(p)
            # Allow the final step to finish before the legs commit.
            if lead>.51:lead-=clampf((gap-.13)*.22,.0,.185)
            if wall_at-g.clock<lead and wall_at>g.clock+.185 and not p.airborne and p.prep<.0:
                p.jump(true,false,.0,block_height(p))
        elif p.uid in support:
            var planned:bool=duty=="set" and g.tactics.pass_id==g.ball.flight_id and g.tactics.runners.has(p.uid)
            _drive(p,support[p.uid],6.34 if planned else 4.43)
            if planned:g.tactics.first_tempo(g,p,left)
            var turn:=atan2(-to_ball.x,-to_ball.z)
            p.facing=rotate_toward(p.facing,turn,.46)
        if p.uid!=receiver and not p.airborne:
            for near in players(g,p.team):
                if near.uid==p.uid or not near.visible:continue
                var sep:=Air.horizontal(p.position-near.position)
                if sep.length_squared()<.78*.78:
                    p.move_dir+=sep.normalized()*(.78-sep.length())*1.06
            if g.mode=="match" and not g.learning and g.last_kind=="serve" and p.team!=g.serving_side:
                g.reception.give_space(g,p)
    # Small changes in speed at the net are observed on the following tick.
    # Neither the route nor an expired timing cue can score a point.
