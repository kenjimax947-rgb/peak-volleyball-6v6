extends "res://qa/play.gd"
## Run one complete match. Use the same defensive inputs as qa/play.gd.
## During an attack press once before the setter releases. No steering,
## separate call, jump, charged click, or extra swing is allowed.
var called:=-1
var targeted:=-1
var called_for:="main"
var requests:=0
var sets_to_player:=0
var speed_log:=[]
var last_logged:=-1
var initial_gap:=.0

func done()->void:
    print("Quick attacks ",requests," calls / ",sets_to_player," actual sets / ",speed_log.size()," hits: ",speed_log)
    check(sets_to_player>=2,"at least two live sets to the attacker")
    check(speed_log.size()>=ceili(sets_to_player*.67),"most reachable attacks connected")
    await super.done()

func drive()->void:
    var ball_id:int=g.ball.flight_id
    if g.last_touch==g.active and g.last_kind=="spike" and last_logged!=ball_id:
        last_logged=ball_id
        var s:Dictionary=g.strike_log[-1]
        var speed:float=s.v.length()*3.6
        print("Attack ",s.take," from ",snapped(initial_gap,.01)," m, ",snapped(speed,.1)," km/h")
        if called_for=="power":check(s.take=="power","power retained through release")
        speed_log.append(snapped(speed,.1))
    if g.approach_pending():
        walk(Vector3.ZERO)
        if called!=ball_id and g.cpu.arrival-g.clock<1.52:
            called=ball_id
            initial_gap=Air.horizontal(g.approach_target()-g.human.position).length()
            requests+=1
            if report:print("    Call #",ball_id," eta ",g.cpu.arrival-g.clock," actor ",g.active," state ",g.human.action)
            called_for="main" if requests%3==0 and "all-power" not in OS.get_cmdline_user_args() else "power"
            if called_for=="power":tap(KEY_E)
            else:click()
            check(g.pass_call and not g.assist.down,"one tap calls for set")
        return
    if g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty=="spike":
        walk(Vector3.ZERO)
        if targeted!=ball_id:
            targeted=ball_id
            sets_to_player+=1
            if report:print("    Set #",ball_id," previous call ",called," time ",g.cpu.arrival-g.clock," last ",g.last_kind," pos ",g.human.position," target ",g.cpu.stance," queued ",g.assist.run_style," jump ",g.assist.jump_queued)
        return
    super.drive()
