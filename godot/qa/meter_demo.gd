extends "res://qa/fixture.gd"
## Use 60 fps. "images" saves a compact window and a regular match view.
func run()->void:
    await setup()
    var capture:bool="images" in OS.get_cmdline_user_args()
    if capture:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../frames"))
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("assist0")
    g.menu_action("feed0")
    g.rng.seed=23071
    tap(KEY_ENTER)
    for k in 3:
        if k==2:
            # Repeat the original set to compare a power hit with the cut.
            g.show_menu()
            g.rng.seed=23071
            tap(KEY_ENTER)
        if capture:root.size=Vector2i(800,450) if k==1 else Vector2i(1440,810)
        for i in 400:
            if g.phase=="ready":break
            await physics_frame
        check(g.phase=="ready" and not g.spike_meter.is_active(),"new ball")
        if k==1:tap(KEY_F5)
        for i in 28:await physics_frame
        match k:
            0:tap(KEY_Q)
            1:tap(KEY_E)
            2:tap(KEY_E)
        for i in 500:
            await process_frame
            if g.spike_meter.is_active() or g.phase=="dead":break
        var m=g.spike_meter
        check(m.is_active(),"actual spike contact "+str(k))
        print("STRIKE ",k," frame ",Engine.get_frames_drawn()," ",m.technique," ",snappedf(m.speed_kmh,.1)," km/h ",roundi(m.force_n)," N, ","%.2f m"%m.height_m)
        if capture:
            for time in [.05,.16,.42]:
                while m.is_active() and m.elapsed<time:await process_frame
                await RenderingServer.frame_post_draw
                var img:=root.get_texture().get_image()
                var path:="res://../frames/hit%d-%02d.png"%[k,roundi(100.*time)]
                check(img.save_png(ProjectSettings.globalize_path(path))==OK,"save "+path)
        for i in 160:
            if not m.is_active():break
            await process_frame
        check(not m.is_active(),"meter exits")
    done()
