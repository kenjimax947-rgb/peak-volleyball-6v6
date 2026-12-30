extends "res://qa/portrait_board.gd"
## Four match kits seen in identical light. Keep arms clear of the adjacent
## print. Compare ribbing, bands, motion folds and crests at a fixed pose.
func run()->void:
    var args:=OS.get_cmdline_user_args()
    if args.size():label=args[0]
    dest=ProjectSettings.globalize_path("res://../../.volley-tools/star32/fabric")
    DirAccess.make_dir_recursive_absolute(dest)
    root.add_child(Court.new())
    root.add_child(Surface.new())
    root.add_child(view)
    cam=view.camera
    for n in 4:
        var p=Athlete.new()
        root.add_child(p)
        p.setup(n,true)
        group.append(p)
    var gallery=preload("res://ui/locker.gd").new()
    for id in [3,12]:
        for i in 4:
            var p=group[i]
            p.outfit(id)
            gallery.set_material(p,[0,3,4,5][i])
            assert(p.model.uniform.get_shader_parameter("libero_kit")==(id==12))
        line(.72,1.,-.10)
        point(1.322 if id==3 else 1.224,2.89/root.size.aspect())
        await grab("front"+str(id))
        line(.65,1.,PI+.26)
        point(1.21 if id==3 else 1.096,2.67/root.size.aspect())
        await grab("back"+str(id))
    for i in 4:
        var p=group[i]
        p.outfit(3)
        gallery.set_material(p,5)
    line(.86,1.,-.23)
    for i in 4:
        var p=group[i]
        p.model.sample(["set","power","block","serve"][i],[-.04,-.073,.0,.021][i])
        p.model.sync_mesh(.62,.7)
    point(1.36,3.4/root.size.aspect())
    await grab("reach")
    quit()
