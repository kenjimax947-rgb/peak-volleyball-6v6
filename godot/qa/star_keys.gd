extends "res://qa/fixture.gd"
## Observe the fullscreen action without changing the desktop during QA.
class WindowProbe extends FixtureGame:
    var toggles:=0
    func toggle_fullscreen()->void:
        toggles+=1

func shortcuts(stage:String)->void:
    var original:bool=g.sound_on
    var initial:int=g.toggles
    tap(KEY_M)
    check(g.sound_on!=original and g.audio._enabled==g.sound_on,"mute "+stage)
    if not g.sound_on:check(not g.audio._stand.playing,"silent stands "+stage)
    tap(KEY_F11)
    check(g.toggles==initial+1,"fullscreen "+stage)
    tap(KEY_M)
    check(g.sound_on==original and g.audio._enabled==original,"restore "+stage)

func run()->void:
    g.free()
    g=WindowProbe.new()
    await setup()
    shortcuts("lobby")
    tap(KEY_K)
    shortcuts("locker")
    check(g.gallery.fullscreen,"remains in locker")
    tap(KEY_K)
    tap(KEY_G)
    shortcuts("banner")
    g.scout._rng.seed=12
    tap(KEY_0)
    check(g.market.page=="reveal" and g.scout.total==10,"started")
    shortcuts("reveal")
    check(g.market.page=="reveal" and g.scout.total==10,"no second receipt")
    tap(KEY_SPACE)
    shortcuts("result")
    tap(KEY_V)
    shortcuts("inspect")
    check(g.market.page=="card" and g.scout.tickets==10,"still inspecting")
    tap(KEY_K)
    shortcuts("fitting")
    check(g.gallery.fullscreen and g.scout.tickets==10,"still fitting")
    await finish_fixture()
