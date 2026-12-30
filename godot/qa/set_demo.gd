extends "res://qa/fixture.gd"
## UI-driven real-time examples for display checks and the gameplay reel.
var flags:=OS.get_cmdline_user_args()
var taking:=false
var seen:={}
var label:=""
var seq:=0
func snap(id:String)->void:
    if "images" not in flags or taking or seen.has(id):return
    taking=true
    seen[id]=true
    await grab("V15-"+id)
    taking=false

func wait_frames(n:int)->void:
    for i in n:await physics_frame

func marker(s:String)->void:
    print("FRAME ",Engine.get_process_frames()," ",s," t=",snapped(g.clock,.01))

func run()->void:
    await setup()
    await ui("shirt12")
    await ui("mode2")
    await ui("mode3")
    if "wall" in flags:await ui("set_defense")
    if "images" in flags:await snap("menu")
    await wait_frames(72 if "movie" in flags else 8)
    marker("START")
    tap(KEY_ENTER)
    await wait_frames(8)
    if not g.third_person:tap(KEY_F5)
    var order:=[1,2,3,4,5,1,3,2]
    if "short" in flags:order=[1,2,3]
    elif "movie" in flags and "full" not in flags:order=[1,2,3,5,4]
    for i in order.size():
        var route:int=order[i]
        seq=i
        for f in 700:
            if g.phase!="dead":break
            await physics_frame
        check(g.phase=="ready","ball in ready state")
        if "pov" in flags and i==1 and g.third_person:tap(KEY_F5)
        if "pov" in flags and i==2 and not g.third_person:tap(KEY_F5)
        if route==g.tactics.selected+1:click(MOUSE_BUTTON_WHEEL_DOWN)
        else:tap(KEY_0+route)
        await wait_frames(9)
        check(g.tactics.selected==route,"route hotkey")
        label=str(i+1)
        marker("READY "+label)
        if i<5:await snap("ready"+label)
        await wait_frames(92 if "movie" in flags else 14)
        click(MOUSE_BUTTON_RIGHT)
        marker("PASS "+label)
        var emitted:=false
        for f in 1400:
            await physics_frame
            if g.phase=="dead":break
            if g.tactics.incoming(g):
                var remaining:float=g.cpu.arrival-g.clock
                if remaining>.5 and remaining<.74 and i<3:snap.call_deferred("feed"+label)
            if g.tactics.flying(g):
                if not emitted:
                    emitted=true
                    marker("SET "+label)
                if g.cpu.arrival-g.clock<.18 and i<5:snap.call_deferred("hit"+label)
        marker("FLOOR "+label)
        print("PLAY ",label," route=",g.tactics.used," type=",g.outcome," touch=",g.last_kind," time=",snapped(g.tactics.actual_time,.001))
        check(g.tactics.completed,"attack connected "+label)
        await wait_frames(31)
        if i<2:await snap("point"+label)
    await wait_frames(230)
    if order.size()==8:
        check(g.phase=="end","full drill completed")
        await snap("end")
        if "movie" in flags:await wait_frames(221)
    if "movie" not in flags:
        if g.phase=="end":tap(KEY_ENTER)
        await wait_frames(8)
        tap(KEY_T)
        await wait_frames(7)
        await snap("help")
    marker("END")
    done()
