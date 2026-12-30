extends "res://qa/rally_impact.gd"
## Record a full first-person five-point 6v6 game. Read the timestamps for
## editing from the actual physics events. No position or score edits.
var printed:=-1
var ended_at:=-1
var cuts:=0
func init_flags()->void:
    num=3
    trial="match"
    difficulty=1
    game_seed=286591
    report=false
    want_shots=false
    hold_early=false

func drive()->void:
    if g.phase=="live" and g.last_touch>=0 and g.ball.flight_id!=printed:
        printed=g.ball.flight_id
        var human:bool=g.last_touch==g.active
        if human or g.last_kind in ["spike","block","serve"]:
            print("ACT ",count," ",g.last_kind," ",Engine.get_frames_drawn()," ",g.last_touch," ",human," ",snapped(g.last_speed,.1))
    if g.phase=="dead" and count!=ended_at:
        ended_at=count
        print("SCORE ",count," ",g.outcome," ",Engine.get_frames_drawn()," ",g.score," ",g.last_floor," ",g.last_touch==g.active)
        if g.last_touch==g.active and g.winner==0 and g.last_floor.is_finite() and g.last_floor.z<0.:cuts+=1
    super.drive()

func done()->void:
    print("END ",Engine.get_frames_drawn()," cuts ",cuts)
    check(cuts>0 and g.block_points>0 and g.floor_pins>0,"actual 6v6 block and pin")
    if DisplayServer.get_name()!="headless":
        for i in 48:await process_frame
        await grab("blast-match")
    await super.done()
