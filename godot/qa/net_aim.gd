extends "res://qa/net_court.gd"
## Drive a real high set with no opposing block. Guard against a steep
## default wrist angle sending a 200+ km/h smash into the upper cord.
func send(pid:int,code:String,arg:=0,x:=.0,z:=.0)->void:
    if code=="block":return
    super.send(pid,code,4 if code=="route" else arg,x,z)

func run()->void:
    var vp:=SubViewport.new()
    vp.own_world_3d=true
    vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
    root.add_child(vp)
    vp.add_child(c)
    var members:={}
    for i in 12:members[i+1]={"slot":i}
    c.start(members,5,[37,99999],1)
    c.rng.seed=934257
    await physics_frame
    for f in 1700:
        await physics_frame
        for id in members:play(id)
        c.step(1./120.)
        if c.phase=="dead":break
    print("HIGH ",c.last_kind," ",c.outcome," speed ",c.last_speed," km/h floor ",c.last_floor," net ",c.last_was_net)
    verify(c.winner==1 and c.last_kind=="spike" and c.last_speed>180. and not c.last_was_net,"high contact clears the tape")
    verify(c.last_floor.is_finite() and c.last_floor.z>.25 and c.last_floor.z<4.5,"landed in opposing front court")
    c.remove_peer(2)
    c.remove_peer(8)
    var u=c.pilots[10]
    var request:={"uid":9,"x":0.,"z":0.,"sprint":false,"aim":110,"yaw":.25,"pitch":-.129,"seq":9000,"rally":c.rally_no,"act":"","arg":0}
    c.feed(10,request)
    verify(c._swap(u,7),"switch within red")
    request.aim=275
    request.seq=9001
    c.feed(10,request)
    verify(u.aim_revision==110 and u.uid==7,"late aim ignored after swap")
    request.uid=7
    request.aim=111
    request.seq=9002
    request.yaw=-.31
    c.feed(10,request)
    verify(absf(angle_difference(u.yaw,PI-.31))<.001,"turn remains responsive")
    verify(not c._swap(u,1),"other team unavailable")
    print("Failures: ",failures)
    quit(1 if failures else 0)
