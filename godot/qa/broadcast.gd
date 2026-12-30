extends "res://qa/quickplay.gd"
## Verify a real match, including the cut back to first-person play and
## the ability to disable side cameras between rallies.
var seen_shots:={}
var photo_count:=0
var portraits:=0
func init_flags()->void:
    difficulty=0
    report=false
    game_seed=1384
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"star32"))

func drive()->void:
    super.drive()
    var cam=g.view.point_cam
    if g.phase=="dead" and g.phase_time>.94 and not seen_shots.has(count):
        seen_shots[count]=true
        if count in [2,5]:
            check(not cam.showing and g.human.model.fp,"stable setting leaves original POV")
        else:
            check(cam.showing and not g.human.model.fp,"broadcast camera enabled")
            if cam.showing:
                var player=g.athletes[cam.hero]
                check(g.view.camera.position.z*player.side>.19,"net out of foreground")
                var skull:Vector3=player.model.to_global(player.model.joints[2].origin)
                var pos:Vector2=g.view.camera.unproject_position(skull)/g.get_viewport().get_visible_rect().size
                print("cut ",count," ",g.score," ",player.number()," winner ",g.winner," direct ",g.last_kind," at ",pos)
                check(pos.x>.18 and pos.x<.82 and pos.y>.072 and pos.y<.76 and player.team==g.winner,"framed")
                portraits+=1
        if DisplayServer.get_name()!="headless":capture.call_deferred(count)
    if g.phase=="ready" and g.phase_time>.085:
        check(not cam.showing and g.human.model.fp,"return to play")
        g.preferences.values.motion=2 if count==1 else 1
        g.preferences.score_shots=count!=4

func capture(n:int)->void:
    await grab("star32/cut"+str(n))
    photo_count+=1

func done()->void:
    check(seen_shots.size()==count and portraits>=3,"observed all round endings")
    if DisplayServer.get_name()!="headless":check(photo_count==count,"recorded all portraits")
    print("cutaway count ",portraits," of ",count)
    await super.done()

