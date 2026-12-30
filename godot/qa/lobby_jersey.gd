extends "res://qa/fixture.gd"
## Escape from the inspection view must never restore a different athlete.
func settled()->void:
    for frame in 4:await RenderingServer.frame_post_draw

func run()->void:
    await setup()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"star32"))
    for size in [Vector2i(1440,810),Vector2i(800,450),Vector2i(1024,768)]:
        root.size=size
        for n in g.Roster.HOME:
            await ui("shirt"+str(n))
            check(g.model_view and g.jersey==n,"inspect "+str(n))
            g.portrait_focus=1
            g.portrait_yaw=-1.73
            tap(KEY_ESCAPE)
            await settled()
            check(g.jersey==n and not g.model_view and g.portrait_yaw==0 and g.portrait_focus==0,"cover reset "+str(n))
            var featured:bool=n in [9,12,18]
            check(root.disable_3d==featured,"viewport "+str(n))
            if featured:
                var asset:Texture2D=g.screen.lobby.poster()
                check(asset!=null and asset.resource_path.get_file()=={9:"matchday.png",12:"setter.png",18:"libero.png"}[n],"poster "+str(n))
            else:
                check(g.human.number()==n and g.human.model.id==g.Roster.home_id(n) and g.human.visible,"rendered number "+str(n))
            if n in [18,12,7] and size!=Vector2i(1024,768):
                await grab("star32/lobby%d_%d"%[n,size.x])
            check(g.screen.hitboxes.has("model") and g.screen.hitboxes.has("start"),"access details "+str(n))
    root.size=Vector2i(1440,810)
    await ui("shirt9")
    tap(KEY_ESCAPE)
    await ui("scout")
    g.scout._rng.seed=12
    await ui("pull10")
    await ui("skip")
    check(g.scout.copies(9,5)>0,"featured from the test seed")
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    await settled()
    await ui("locker")
    tap(KEY_4)
    tap(KEY_ENTER)
    tap(KEY_ESCAPE)
    await settled()
    check(g.scout.wearing(9)==5 and g.screen.lobby.poster()==null and not root.disable_3d,"gold shirt on live cover")
    await grab("star32/lobby_worn")
    await ui("model")
    check(g.model_view and g.jersey==9,"inspect custom kit")
    await ui("locker")
    tap(KEY_1)
    tap(KEY_ENTER)
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    await settled()
    check(g.scout.wearing(9)==0 and root.disable_3d,"restore static art")
    await finish_fixture()
