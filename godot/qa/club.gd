extends "res://qa/fixture.gd"
## Validate all seven kits, both scoreboards and the two ends of the court.
func run()->void:
    await setup()
    var crest:Texture2D=g.screen.lobby.HOME
    check(crest==g.hall.HOME_CREST and crest.resource_path=="res://assets/zafu.png","one home emblem")
    var away:Texture2D=g.tour.crest(g.tour.stage)
    check(away!=null and away!=crest and not g.hall._away_crests.is_empty(),"away badge for selected school")
    for sign in g.hall._away_crests:check(sign.texture==away,"arena matches the selected school")
    var badges:=[0,0]
    var names:=0
    for item in g.hall.get_children():
        if item is Sprite3D:
            if item.texture==crest:badges[0]+=1
            if item.texture==away:badges[1]+=1
        if item is Label3D and item.text=="农 林":names+=1
    check(badges==[4,2] and names==2,"home and away signs "+str(badges))
    var home_numbers:={7:0,12:1,3:2,9:3,11:4,5:5,18:12}
    for number in home_numbers:
        g.menu_action("shirt"+str(number))
        await process_frame
        var kit:Texture2D=g.human.model.uniform.get_shader_parameter("kit")
        var path:String="res://assets/kit%02d.png"%home_numbers[number]
        check(kit.resource_path==path and kit.get_size()==Vector2(2048,1024),"home kit "+str(number))
        var source:=ProjectSettings.globalize_path("res://../blender/rig/kit-%d.png"%number)
        check(FileAccess.get_sha256(path)==FileAccess.get_sha256(source),"Blender kit "+str(number))
    g.menu_action("shirt9")
    g.menu_action("mode0")
    tap(KEY_ENTER)
    await process_frame
    for p in g.athletes:
        if not p.visible or p.team==0:continue
        var kit:Texture2D=p.model.uniform.get_shader_parameter("kit")
        check(kit.get_size()==Vector2(1024,512),"away kit "+str(p.uid))
    print("Home jerseys ",home_numbers.size(),"  scoreboards ",names,"  crests ",badges)
    done()
