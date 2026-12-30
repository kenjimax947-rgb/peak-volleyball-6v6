extends SceneTree
## Bake only the additional numbered atlases. The original kits are read-only.
const Home=preload("res://qa/home_kit.gd")
const Roster=preload("res://roster.gd")

func _initialize()->void:call_deferred("bake")

func bake()->void:
    if DisplayServer.get_name()=="headless":
        push_error("Kit printing requires a rendering driver")
        quit(1)
        return
    var vp:=SubViewport.new()
    vp.size=Vector2i(1024,512)*Home.SCALE
    vp.disable_3d=true
    root.add_child(vp)
    var kit:=Home.Uniform.new()
    kit.seal=load("res://assets/zafu.png")
    kit.scale=Vector2.ONE*Home.SCALE
    vp.add_child(kit)
    for i in 12:
        if i==6:
            vp.remove_child(kit)
            kit.free()
            kit=Away.new()
            kit.scale=Vector2.ONE*Home.SCALE
            vp.add_child(kit)
        kit.number=Roster.number(14+i)
        kit.queue_redraw()
        vp.render_target_update_mode=SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        var img:=vp.get_texture().get_image()
        img.convert(Image.FORMAT_RGB8)
        var path:="res://assets/kit%02d.png"%(14+i)
        if img.save_png(ProjectSettings.globalize_path(path))!=OK:
            push_error("Failed to bake "+path)
            quit(1)
            return
        print(path," #",kit.number)
    quit()

class Away extends Home.Uniform:
    var background:Texture2D
    func _ready()->void:
        super._ready()
        # The away kit has a vertical gradient. Sample the unprinted cloth
        # at the left of each number to preserve the original team design.
        var cloth:Image=load("res://assets/kit06.png").get_image()
        for area in [Rect2i(181,164,152,194),Rect2i(712,190,112,148)]:
            for y in range(area.position.y,area.end.y):
                cloth.fill_rect(Rect2i(area.position.x,y,area.size.x,1),cloth.get_pixel(area.position.x,y))
        background=ImageTexture.create_from_image(cloth)
    func _draw()->void:
        draw_texture(background,Vector2.ZERO)
        var w:=94. if number==1 else 205.
        label(Vector2(256,260),str(number),latin,209,Color("fff7ed"),Color("300609"),w)
        label(Vector2(768,265),str(number),latin,152,Color("fff7ed"),Color("300609"),w*.73)
