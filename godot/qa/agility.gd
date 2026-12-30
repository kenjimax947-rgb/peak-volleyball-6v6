extends "res://qa/fixture.gd"
## Run at the production 120 Hz physics rate. No setter feed or assist command.
const HZ:=120
const JOG:=6.43

func ticks_until(axis:Vector3,threshold:float)->int:
    for i in 32:
        await physics_frame
        if g.human.velocity.dot(axis)>=threshold:return i+1
    return -1

func run()->void:
    await setup()
    g.menu_action("mode1")
    g.menu_action("feed0")
    tap(KEY_ENTER)
    await physics_frame
    check(Engine.physics_ticks_per_second==HZ and g.mode=="spike","free spike at 120 Hz")
    var p=g.human
    var home:=Vector3(0,.002,5.)
    p.reset_at(home)
    key(KEY_D,true)
    var start:int=await ticks_until(Vector3.RIGHT,JOG-.01)
    key(KEY_D,false)
    var x:float=p.position.x
    var stop:int=await ticks_until(Vector3.LEFT,-.001)
    var slide:float=p.position.x-x
    key(KEY_D,true)
    await ticks_until(Vector3.RIGHT,JOG-.01)
    key(KEY_D,false)
    key(KEY_A,true)
    var reverse:int=await ticks_until(Vector3.LEFT,.001)
    print("Start %d ticks, brake %d ticks / %.3f m, reverse %d ticks (120 Hz)"%[start,stop,slide,reverse])
    check(start>0 and start<=12,"full speed within 100 ms")
    check(stop>0 and stop<=8 and absf(slide)<.23,"short stop")
    check(reverse>0 and reverse<=8,"reverse within 67 ms")
    await ticks_until(Vector3.LEFT,JOG-.01)
    key(KEY_A,false)
    key(KEY_W,true)
    for i in 12:await physics_frame
    check(absf(p.velocity.x)<.5 and -p.velocity.z>JOG*.9,"90 degree turn")
    key(KEY_D,true)
    for i in 24:await physics_frame
    var diagonal:=(Vector3.FORWARD+Vector3.RIGHT).normalized()
    check(absf(p.velocity.dot(diagonal)-JOG)<.01,"diagonal speed capped")
    key(KEY_SHIFT,true)
    for i in 15:await physics_frame
    check(absf(p.velocity.dot(diagonal)-8.16)<.01,"sprint speed retained")
    for k in [KEY_D,KEY_W,KEY_SHIFT]:key(k,false)
    var axes:=[Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.RIGHT]
    for keys in [[KEY_W,KEY_A,KEY_S,KEY_D],[KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]]:
        for i in 4:
            p.reset_at(home)
            key(keys[i],true)
            for frame in 25:await physics_frame
            check(absf(p.velocity.dot(axes[i])-JOG)<.01,OS.get_keycode_string(keys[i])+" direction")
            key(keys[i],false)
    check(g.phase=="ready","manual feed stayed idle")
    # A finger can land on the opposite key before the first one lifts.
    p.reset_at(home)
    key(KEY_A,true)
    for i in 12:await physics_frame
    key(KEY_RIGHT,true)
    for i in 8:await physics_frame
    check(p.velocity.x>.5,"newer direction wins overlap")
    key(KEY_LEFT,true)
    await physics_frame
    check(g.manual_dir.x<0.,"third key wins across layouts")
    key(KEY_LEFT,false)
    await physics_frame
    check(g.manual_dir.x>0.,"fall back to newest held key across layouts")
    key(KEY_RIGHT,false)
    for i in 6:await physics_frame
    check(p.velocity.x<-.5,"release resumes held direction")
    key(KEY_A,false)
    for edge in [[KEY_UP,KEY_DOWN,Vector3.FORWARD],[KEY_DOWN,KEY_UP,Vector3.BACK],
                 [KEY_LEFT,KEY_RIGHT,Vector3.LEFT],[KEY_RIGHT,KEY_LEFT,Vector3.RIGHT]]:
        var outward:Vector3=edge[2]
        p.reset_at(home)
        key(edge[0],true)
        for i in 175:await physics_frame
        check(absf(p.velocity.dot(outward))<.01,"no outward speed at boundary")
        var boundary:Vector3=p.position
        key(edge[0],false)
        key(edge[1],true)
        await physics_frame
        check((boundary-p.position).dot(outward)>.001,"leave boundary immediately")
        key(edge[1],false)
    # An assisted step must not turn sideways input into forward motion.
    p.reset_at(home)
    g.manual_dir=Vector3.RIGHT
    g.assist._approach(g,home+Vector3.FORWARD*.1)
    check(g.manual_dir==Vector3.RIGHT and not p.guided_step,"cut across assisted run")
    g.manual_dir=Vector3.ZERO
    g.assist._approach(g,home+Vector3.FORWARD*.1)
    check(g.manual_dir.z<0. and p.guided_step,"release resumes assistance")
    await done()
