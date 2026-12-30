extends SceneTree
## Bake the team textures once, outside gameplay. The emblem remains the
## school's own artwork. Only the square page margin is masked off.
const NUMBERS={0:7,1:12,2:3,3:9,4:11,5:5,12:18}
const RIG="res://../blender/rig/"
const SCALE=2
func _initialize()->void:call_deferred("bake")
func bake()->void:
    var original:=Image.load_from_file(ProjectSettings.globalize_path(RIG+"zafu-crest.jpg"))
    if not original or original.get_size()!=Vector2i(260,260):
        push_error("Missing official crest source")
        quit(1)
        return
    # Leave a slim white border outside the complete green circular rule.
    var seal:=original.get_region(Rect2i(10,12,240,240))
    seal.convert(Image.FORMAT_RGBA8)
    for y in 240:
        for x in 240:
            var d:=Vector2(x-119.5,y-119.5).length()
            if d<117.:continue
            var c:=seal.get_pixel(x,y)
            c.a=1.-smoothstep(117.,119.,d)
            seal.set_pixel(x,y,c)
    if seal.save_png(ProjectSettings.globalize_path("res://assets/zafu.png"))!=OK:
        quit(1)
        return
    if DisplayServer.get_name()=="headless":
        print("Crest ready, use a rendering driver for kit printing")
        quit()
        return
    var vp:=SubViewport.new()
    vp.size=Vector2i(1024,512)*SCALE
    vp.disable_3d=true
    root.add_child(vp)
    var kit=Uniform.new()
    kit.seal=ImageTexture.create_from_image(seal)
    kit.scale=Vector2.ONE*SCALE
    vp.add_child(kit)
    for id in NUMBERS:
        kit.number=NUMBERS[id]
        kit.queue_redraw()
        vp.render_target_update_mode=SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
        var img:=vp.get_texture().get_image()
        img.convert(Image.FORMAT_RGB8)
        for path in [RIG+"kit-%d.png"%kit.number,"res://assets/kit%02d.png"%id]:
            if img.save_png(ProjectSettings.globalize_path(path))!=OK:
                push_error("Failed to bake "+path)
                quit(1)
                return
        print("Home kit #",kit.number," ",img.get_size())
    quit()

class Uniform extends Node2D:
    var seal:Texture2D
    var number:=9
    var han:=SystemFont.new()
    var latin:=SystemFont.new()
    func _ready()->void:
        han.font_names=PackedStringArray(["Microsoft YaHei","DengXian","SimHei"])
        han.font_weight=800
        latin.font_names=PackedStringArray(["Impact","Bahnschrift","Arial Black"])
        latin.font_weight=900
    func mark(pts:Array,col:Color)->void:
        var a:=PackedVector2Array()
        for i in range(0,pts.size(),2):a.push_back(Vector2(pts[i],pts[i+1]))
        draw_colored_polygon(a,col)
    func label(at:Vector2,word:String,f:Font,px:int,ink:Color,edge:Color,w:float)->void:
        var width:=f.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
        draw_set_transform(at,0,Vector2(w/width,1.))
        var base:=Vector2(-width*.5,(f.get_ascent(px)-f.get_descent(px))*.5)
        if edge.a>0:draw_string_outline(f,base,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,edge)
        draw_string(f,base,word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)
        draw_set_transform(Vector2.ZERO)
    func _draw()->void:
        var libero:=number==18
        var top:=Color("fafdff" if libero else "2089fa")
        var base:=Color("badbf9" if libero else "1339bc")
        var dark:=Color("336fc3" if libero else "0c3074")
        var stripe:=Color("1a85da" if libero else "48d7fc")
        var ink:=Color("072864" if libero else "fffdfa")
        var edge:=Color.WHITE if libero else Color("061e58")
        for y in 512:draw_rect(Rect2(0,y,1024,1),top.lerp(base,float(y)/512.),true)
        for cx in [256,768]:
            for side in [-1,1]:
                draw_set_transform(Vector2(cx,0),0,Vector2(side,1))
                for k in 6:
                    var h:=286.+k*27.
                    mark([0,h+52,60,h+52,172,h+4,172,h+23,63,h+59,0,h+59],Color(1.,1.,1.,.075))
                mark([37,0,256,0,256,512,134,512,163,277,197,167,145,92,59,53],dark)
                mark([60,51,147,89,197,169,142,98,55,65],stripe)
                mark([67,64,139,97,177,149,135,101,66,70],ink)
                mark([197,181,151,271,138,450,166,274],stripe)
                mark([145,352,157,309,137,452],ink)
                for j in 10:draw_rect(Rect2(194,211+15*j,23,4),Color(1.,1.,1.,.12))
                draw_rect(Rect2(0,483,256,5),Color(0.,.025,.17,.46))
        draw_set_transform(Vector2.ZERO)
        # Opposite chest carries the equipment maker's two speed stripes.
        mark([658,149,699,128,674,149],ink)
        mark([681,149,719,128,698,149],stripe)
        draw_texture_rect(seal,Rect2(799,103,81,82),false)
        label(Vector2(256,130),"农  林",han,39,ink,Color.TRANSPARENT,125.)
        var w:=142. if number<10 else 201.
        label(Vector2(256,260),str(number),latin,209,ink,edge,w)
        label(Vector2(768,271),str(number),latin,152,ink,edge,w*.73)
        mark([220,369,231,361,293,361,282,369],stripe)
