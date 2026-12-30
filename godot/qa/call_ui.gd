extends "res://qa/fixture.gd"
## Inject just the call data so each role can be checked at a fixed instant.
func example(n:int,bots:bool=false)->void:
    g.begin(n,"match",1,bots)
    g.third_person=bots or n!=9
    g.phase="live"
    g.last_team=0
    g.touches=1
    g.cpu.receiver=1
    g.cpu.duty="set"
    g.cpu.arrival=g.clock+.7
    g.cpu.stance=Vector3(.85,.0,1.6)
    g.cpu.prepares_attack=true
    g.cpu.routes.feet={3:Vector3(-3.84,0,1.01),2:Vector3(-.25,0,.96)}
    g.ball.hold(Vector3(-.7,3.24,2.2))
    g.tactics.route=1
    g.tactics.hitter=3
    g.tactics.target=Vector3(-3.59,3.013,.605)
    g.tactics.duration=.704
    g.tactics.setter=1
    g.tactics.pass_id=g.ball.flight_id
    g.tactics.decoy=2
    g.tactics.reason="左侧拦网未到位"
    g.tactics.runners={3:1,2:2}
    g.clock=.18
    g.view.reset(g)

func snapshot(id:String)->void:
    if "images" not in OS.get_cmdline_user_args():return
    for i in 5:await RenderingServer.frame_post_draw
    var folder:=ProjectSettings.globalize_path("user://")
    var shot:=root.get_texture().get_image()
    var output:=folder.path_join("call-%d-%s.png"%[shot.get_width(),id])
    check(shot.save_png(output)==OK,"save "+id)
    print(output)

func run()->void:
    await setup()
    g.set_physics_process(false)
    example(9)
    var card=g.screen.call_hud
    check(card.current(g).hitter==g.active,"called player")
    check(g.approach_name()=="平拉开","hitter and caller agree")
    await snapshot("hitter")
    g.tactics.team=1
    check(card.current(g).is_empty(),"do not reveal opposing calls")
    g.tactics.team=0
    for key_name in ["paused_play","replaying","focus","learning"]:
        g.set(key_name,true)
        check(card.current(g).is_empty(),"hidden "+key_name)
        g.set(key_name,false)
    g.phase="dead"
    check(card.current(g).is_empty(),"no old calls after whistle")
    example(12)
    check(card.current(g).setter==g.active,"setter")
    await snapshot("setter")
    example(3)
    g.tactics.changed=true
    g.tactics.reason="一传不到位"
    g.tactics.route=4
    g.tactics.runners[3]=4
    check(card.current(g).decoy==g.active,"decoy")
    await snapshot("decoy")
    example(9,true)
    g.tactics.delivery=g.ball.flight_id
    g.cpu.duty="spike"
    g.cpu.receiver=3
    g.cpu.prepares_attack=false
    g.last_kind="set"
    g.last_touch=1
    g.touches=2
    check(not card.current(g).is_empty(),"spectator")
    await snapshot("bots")
    g.mode="set"
    check(card.current(g).is_empty(),"drills unaffected")
    done()
