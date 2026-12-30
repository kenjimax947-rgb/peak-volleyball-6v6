extends RefCounted
## Drawn in the same 1600 x 900 coordinate system as the main overlay.
const GLASS=Color("071b33ef")
const EDGE=Color("7193b788")
const SUB=Color("d4e6f5")
const CENTER=Vector2(800,450)

func render(o,g,t)->void:
    if t.state=="done":
        _finish(o,t)
        return
    if t.state in ["good","retry"]:
        _feedback(o,t)
        return
    if t.index==0:
        _destination(o,g,t)
    else:
        o._track_ball()
        if t.index==1:_sight(o,g)
        if t.index in [2,5,6]:
            o._aim()
            o._map()
            if g.running_lesson:o.route_hud.render(o,g)
    _header(o,t)
    _action(o,t)
    _shortcuts(o)

func _header(o,t)->void:
    o._rect(42,34,418,110,GLASS,12,EDGE)
    o._rect(62,53,86,38,o.BLUE,6)
    o._txt("%02d / 07"%(t.index+1),105,72,22,o.WHITE,o.digits,1)
    o._txt("新手教程",166,72,21,o.MUTED,o.bold)
    o._txt(t.titles[t.index],62,115,27,o.WHITE,o.bold)
    for i in 7:
        var tint:Color=o.YELLOW if i==t.index else (o.CYAN if t.medals.has(i) else Color("395673"))
        o._rect(281+i*23,69,18,6,tint,3)
    if t.state=="hold":
        o._rect(42,158,188,51,o.YELLOW,9)
        for x in [60,70]:o._rect(x,173,6,21,o.INK,2)
        o._txt("停球讲解",94,183,24,o.INK,o.bold)

func _action(o,t)->void:
    # Keep the centre and the far side of the court visible while aiming.
    var key:String=o._hint(t.key)
    var instruction:String=o._hint(t.instruction)
    var detail:String=o._hint(t.detail)
    var note:String=o._hint(t.note)
    var ink:Color=o.YELLOW if t.state=="hold" else o.CYAN
    var key_size:=28 if key.length()<6 else 23
    var key_width:=maxf(86.,o.bold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,key_size).x+36.)
    var text_x:=68.+(key_width+20. if key!="" else 0.)
    var line_width:float=o.bold.get_string_size(instruction,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
    var detail_width:float=o.text_font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
    var width:=maxf(480.,maxf(text_x+line_width-16.,detail_width+52.))
    o._rect(42,691,width,162,GLASS,13,EDGE)
    o._rect(42,709,5,121,ink,2)
    if key!="":
        o._rect(68,711,key_width,54,ink,8)
        o._txt(key,68+key_width*.5,738,key_size,o.INK,o.bold,1)
    o._txt(instruction,text_x,738,32,o.WHITE,o.bold)
    o._txt(detail,68,801,23,SUB,o.text_font)
    if t.progress>=0.:
        var track:=width-52.
        var fraction:=clampf(t.progress,0.,1.)
        o._rect(68,830,track,6,Color("355777"),3)
        if fraction>0.:o._rect(68,830,maxf(6.,fraction*track),6,ink,3)
    if t.note!="":
        var note_w:float=o.bold.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+42.
        o._rect(42,629,note_w,50,GLASS,8,o.YELLOW)
        o._txt(note,63,654,22,o.YELLOW,o.bold)

func _shortcuts(o)->void:
    o._rect(1110,794,448,59,GLASS,10,EDGE)
    var x:=1130.
    var pad:bool=o.g.pad.active
    for pair in [[o._key("replay"),"重练"],["Y" if pad else "N","跳过"],["Start" if pad else "Esc","暂停"]]:
        var w:=63. if pair[0].length()>1 else 38.
        o._rect(x,805,w,37,Color("264666"),6)
        o._txt(pair[0],x+w*.5,823,21,o.WHITE,o.bold,1)
        o._txt(pair[1],x+w+11,823,21,SUB,o.bold)
        x+=137

func _destination(o,g,t)->void:
    var delta:Vector3=t.goal-g.human.position
    var d:=Vector2(delta.x,delta.z).length()
    var cam:Camera3D=g.view.camera
    var pt:Vector2=o._world(t.goal)
    var anchor:=Vector2(800,598)
    if d>.38:
        if not cam.is_position_behind(t.goal) and Rect2(108,188,1384,514).has_point(pt):
            anchor=pt-Vector2(0,72)
            o._line(anchor+Vector2(0,26),pt-Vector2(0,13),o.CYAN,3)
            o.draw_circle(pt-Vector2(0,13),6,o.CYAN)
        else:
            # Court-relative offsets still work when the target is behind us.
            var dir:=Vector2(delta.x,delta.z).normalized()
            anchor=CENTER+Vector2(dir.x*358.,dir.y*151.)
            var tip:=anchor+dir*110.
            var side:=Vector2(-dir.y,dir.x)
            o.draw_colored_polygon(PackedVector2Array([tip+dir*14.,tip-dir*9.+side*12.,tip-dir*9.-side*12.]),o.CYAN)
    o._rect(anchor.x-89,anchor.y-23,178,46,GLASS,8,o.CYAN)
    o._txt("已到位" if d<=.38 else "目标   %.1f m"%d,anchor.x,anchor.y,22,o.CYAN,o.bold,1)
    o._map()
    var mp:Vector2=o._map_pos(t.goal)
    o.draw_arc(mp,9.,0.,TAU,32,o.CYAN,2.8,true)

func _sight(o,g)->void:
    var cam:Camera3D=g.view.camera
    var pos:Vector2=o._world(g.ball.position)
    var locked:bool=not cam.is_position_behind(g.ball.position) and pos.distance_to(CENTER)<38.
    var tone:Color=o.CYAN if locked else o.WHITE
    for i in 4:
        var dir:=Vector2.RIGHT.rotated(i*PI*.5)
        o._line(CENTER+dir*10.,CENTER+dir*28.,o.INK,7.)
        o._line(CENTER+dir*10.,CENTER+dir*28.,tone,3.)
    o.draw_circle(CENTER,5.,o.INK)
    o.draw_circle(CENTER,3.,tone)
    if not cam.is_position_behind(g.ball.position) and Rect2(34,34,1532,832).has_point(pos):
        o.draw_arc(pos,38.,0.,TAU,48,o.CYAN if locked else o.YELLOW,2.6,true)

func _shade(o)->void:
    o.draw_rect(Rect2(-o.origin/o.unit,o.size/o.unit),Color("03132794"))

func _feedback(o,t)->void:
    _shade(o)
    _header(o,t)
    var ok:bool=t.state=="good"
    var tint:Color=o.CYAN if ok else o.YELLOW
    o._rect(382,278,836,348,GLASS,16,EDGE)
    o._rect(731,311,138,39,tint,6)
    o._txt("本节通过" if ok else "再试一次",800,330,21,o.INK,o.bold,1)
    o._txt(o._hint(t.instruction),800,398,36,o.WHITE,o.bold,1)
    o._txt(o._hint(t.detail),800,459,24,SUB,o.text_font,1)
    if ok:
        o._button("lesson_retry","重练本节",506,524,208,64)
        var next_title:="查看结果" if t.index==6 else "下一步"
        o._button("lesson_next",next_title+("    A" if o.g.pad.active else "    Enter"),730,524,364,64,false,true,24)
    else:
        o._button("lesson_retry","再试一次    A" if o.g.pad.active else "再试一次    Enter",615,524,370,64,false,true,24)
    _shortcuts(o)

func _finish(o,t)->void:
    _shade(o)
    o._rect(420,143,760,614,GLASS,18,EDGE)
    o._txt("新手教程",800,216,27,o.CYAN,o.bold,1)
    var total:int=7-t.first_lesson
    o._txt(("全部通过" if total==7 else "专项练习通过") if t.passed==total else "教程结束",800,293,46,o.WHITE,o.bold,1)
    o._txt("已通过  %d / %d  节"%[t.passed,total],800,361,25,SUB,o.bold,1)
    for i in total:o._rect(803-29*total+58*i,402,52,8,o.YELLOW if t.medals.has(i+t.first_lesson) else Color("365672"),4)
    o._button("lesson_match","进入 6V6 比赛",512,463,576,72,false,true,27)
    o._button("lesson_free","自由扣球",512,553,576,65)
    o._button("tutorial","重新学习",512,636,279,61)
    o._button("back","返回选人",809,636,279,61)
