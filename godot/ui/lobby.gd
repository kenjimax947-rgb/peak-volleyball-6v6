extends RefCounted
## The lineup and the training page share one live 3D player and rotation.
## Coordinates are in the overlay's virtual 1600 x 900 canvas.
const HOME=preload("res://assets/zafu.png")
const SHIRT=preload("res://ui/jersey.svg")
const LIBERO=preload("res://ui/libero.svg")
const BRAND=preload("res://ui/spike.svg")
const GLYPHS=preload("res://ui/glyphs.svg")
const WHITE=Color("f6faff")
const HINT=Color("aec6e6")
const GOLD=Color("deff44")
const ICE=Color("68e5ff")
const INK=Color("06152e")
const LINES=Color("88c0ff40")
const Roster=preload("res://roster.gd")
var s
var g
var headline:=FontVariation.new()
var jersey_font:=SystemFont.new()
var italic:=FontVariation.new()
var wash:GradientTexture1D
var vignette:GradientTexture1D
var floor_fade:GradientTexture1D
var shade:GradientTexture1D

func setup(overlay)->void:
    s=overlay
    g=s.g
    jersey_font.font_names=PackedStringArray(["Impact","Bahnschrift","Arial","Helvetica Neue"])
    headline.base_font=s.bold
    headline.variation_transform=Transform2D(Vector2(1.,.16),Vector2.DOWN,Vector2.ZERO)
    headline.variation_embolden=.041
    italic.base_font=jersey_font
    italic.variation_transform=Transform2D(Vector2(1.,.17),Vector2.DOWN,Vector2.ZERO)
    wash=s._gradient([0.,.21,.4,.48,.54,1.],[Color("05122bff"),Color("081b3bfb"),Color("09204bea"),Color("07235448"),Color("08265300"),Color("07163300")])
    vignette=s._gradient([0.,.56,.75,.87,1.],[Color("06133000"),Color("06133000"),Color("06133000"),Color("06143366"),Color("04122def")])
    shade=s._gradient([0.,.39,.56,.83,1.],[Color("010d1c12"),Color("010d1c00"),Color("010d1c17"),Color("010d1cf9"),Color("010d1cff")])
    floor_fade=s._gradient([0.,.2,.64,.84,1.],[Color("0413287d"),Color("06112b00"),Color("03122800"),Color("05112dd9"),Color("041332ff")])

func icon(id:int,x:float,y:float,d:float,tint:Color=WHITE)->void:
    s.draw_texture_rect_region(GLYPHS,Rect2(x-d*.5,y-d*.5,d,d),Rect2(id*96,0,96,96),tint)

func panel(x:float,y:float,w:float,h:float,c:Color,cut:float=10.,edge:Color=Color.TRANSPARENT)->void:
    var pts:=PackedVector2Array([Vector2(x+cut,y),Vector2(x+w,y),Vector2(x+w-cut,y+h),Vector2(x,y+h)])
    s.draw_colored_polygon(pts,c)
    if edge.a>.0:
        pts.append(pts[0])
        s.draw_polyline(pts,edge,1.6,true)

func _rule(x:float,y:float,w:float,color:Color=LINES)->void:
    s._line(Vector2(x,y),Vector2(x+w,y),color,1.4)

func _action(key:String,r:Rect2)->bool:
    s.hitboxes[key]=r
    return s.selected==key

func _main_action(key:String,label:String,y:float,shortcut:String,detail:String)->void:
    var hot:=_action(key,Rect2(64,y,642,79))
    panel(64,y+5,642,79,Color("7a9526"),16)
    panel(64,y,642,79,Color("ffed83") if hot else GOLD,16)
    for i in 3:panel(566.+20*i,y,28,79,Color("b7d73a"),16)
    if shortcut!="":
        s._rect(98,y+23,77,34,Color("182743"),4.)
        s._txt(shortcut,136,y+40,18,GOLD,s.digits,1)
    s._txt(label,193,y+37,36,INK,headline)
    s._txt(detail,542,y+40,21,Color("554416"),s.bold,2)
    icon(8,654+3.*sin(g.stage_time*3.),y+39,37,INK)

const POSTERS={
    9:preload("res://assets/star/matchday.png"),
    12:preload("res://assets/star/setter.png"),
    18:preload("res://assets/star/libero.png"),
}
const FACES=preload("res://assets/star/lineup.png")
const RARE=preload("res://assets/star/rare.png")
const LEGEND=preload("res://assets/star/legend.png")

const LIME=Color("deff44")
const PAPER=Color("f6fbff")
const SKY=Color("68e5ff")
const GRAY=Color("adc3d6")
const DARK=Color("071626")
const GLASS=Color("0b1a2acb")
const HAIR=Color("b1d9ff35")

func portrait(n:int,rect:Rect2,tint:Color=Color.WHITE,stars:int=3)->void:
    var index:int=[0,1,2,3,4,5,6,7,9,8,10,12,13][Roster.HOME.find(n)]
    var src:Texture2D=LEGEND if stars==5 else RARE if stars==4 else FACES
    var side:=src.get_width()*.25
    s.draw_texture_rect_region(src,rect,Rect2((index%4)*side+3,floori(index/4.)*side+3,side-6,side-6),tint)

func _header()->void:
    var pad:Vector2=s.origin/s.unit
    s._rect(-pad.x,-pad.y,1600+pad.x*2,94+pad.y,Color("040f1fd1"),0)
    _rule(-pad.x,94,1600+pad.x*2,HAIR)
    s.draw_texture_rect(BRAND,Rect2(48,18,76,55),false)
    s._txt("巅峰排球",133,44,33,PAPER,headline)
    s._txt("6V6",280,46,30,LIME,italic)
    for i in 5:
        var x:=362.+i*145
        var hot:=_action(["lobby","upgrade","scout","locker","online"][i],Rect2(x,7,139,79))
        var active:bool=i==(1 if g.upgrading else 0)
        s._txt(["比赛大厅","球员成长","球星招募","更衣室","好友联机"][i],x+69,45,24,LIME if active or hot else PAPER,s.bold,1)
        if active:s._rect(x+23,89,92,5,LIME,1)
        if i==2 and g.scout.tickets>0:s.draw_circle(Vector2(x+123,32),4.5,Color("ff9652"))
    icon(6,1130,47,23,LIME)
    _value("%d 场   %d 胜"%[g.matches,g.wins],1153,46,138,20,GRAY,s.bold,0)
    for i in 4:
        var x:=1336.+62*i
        var hot:=_action(["sound","help","settings","exit"][i],Rect2(x-27,17,54,58))
        icon([4 if g.sound_on else 5,1,2,3][i],x,47,29,LIME if hot else PAPER)
        if hot and g.pause_panel=="":
            s._rect(x-59,96,118,34,DARK,6)
            s._txt(["关闭音效" if g.sound_on else "开启音效","操作说明","比赛设置","退出游戏"][i],x,113,18,PAPER,s.bold,1)

func _segment(code:String,label:String,x:float,y:float,w:float,on:bool)->void:
    var hot:=_action(code,Rect2(x,y,w,44))
    s._rect(x,y,w,44,Color("e6f2f9") if on else Color("265379") if hot else Color("0a1a2fa8"),6,Color.TRANSPARENT if on else HAIR)
    s._txt(label,x+w*.5,y+21,21,DARK if on else PAPER,s.bold,1)

func _modes_content()->void:
    var mode:int=g.current_mode
    for i in 3:
        var x:=72.+153*i
        var on:bool=mini(mode,2)==i
        var hot:=_action("drills" if i==2 and on else "mode"+str(i),Rect2(x,128,142,53))
        s._rect(x,128,142,53,Color("156385") if on else GLASS,26,SKY if on or hot else HAIR)
        icon([6,7,10][i],x+25,155,22,SKY if on else PAPER)
        s._txt(["高校闯关","自由扣球","专项训练"][i],x+85,153,22,PAPER,s.bold,1)
    var ongoing:bool=g.clutch.wins in [1,2]
    var cup_width:=219 if ongoing else 160
    var cup:=_action("clutch",Rect2(531,128,cup_width,53))
    s._rect(531,128,cup_width,53,LIME if cup else Color("243527ed"),26,LIME)
    s._txt("V" if not g.pad.active else "›",557,154,22,INK if cup else LIME,s.digits,1)
    s._txt("决胜三局",622,153,23,INK if cup else LIME,s.bold,1)
    if ongoing:s._txt("%d/3"%g.clutch.wins,705,153,22,INK if cup else LIME,s.digits,1)
    var t=g.tour
    var i:int=t.stage
    if mode==0:
        s._txt("浙江高校巡回赛",69,252,68,PAPER,headline)
        var hot:=_action("tour",Rect2(70,302,610,49))
        s._txt("第 %02d 关"%(i+1),74,326,23,SKY,s.bold)
        _value(t.school(i),192,326,335,24,PAPER,s.bold,0)
        s._txt("选择关卡",553,325,20,LIME if hot else SKY,s.bold)
        icon(8,655,326,22,LIME if hot else SKY)
        s.draw_texture_rect(HOME,Rect2(69,364,76,76),false)
        s._txt("农林",158,401,30,PAPER,s.bold)
        s._txt("VS",286,400,37,LIME,italic,1)
        s.draw_texture_rect(t.crest(i),Rect2(342,368,68,68),false)
        _value(t.opponent(i),427,401,256,30,PAPER,s.bold,0)
    else:
        s._txt(s.NAMES[mode],69,252,65,PAPER,headline)
        if mode in [1,3]:_toggle("defense" if mode==1 else "set_defense","对方拦防",460,255,g.training_defense if mode==1 else g.set_defense)
        _value(s._explain(),74,329,620,23,PAPER,s.text_font,0)
        if mode==1 and g.assist.enabled:
            # Same order and colours as the in-air release strip.
            for k in 3:
                var edge:=74.+k*204.
                var shade:Color=s.swing_hud.COLOR[k]
                s._rect(edge,373,191,52,Color("0f2944"),6)
                s._rect(edge,381,4,36,shade,2)
                s._txt(["早松","高点","晚松"][k],edge+18,399,20,shade,s.bold)
                s._txt(["平打后场","压腕重扣","收力轻打"][k],edge+78,399,23,PAPER,s.bold)
        elif mode==1:s._txt("每组 8 球     /     手动要球会交替喂快球、高球和后攻",74,398,21,SKY,s.bold)
        else:
            for k in 5:_segment("mode"+str(k+2),["接发球","二传","拦网","鱼跃","连防"][k],72.+k*122,378,114,mode==k+2)
    _rule(74,452,600,HAIR)
    if mode<2:
        s._txt("赛制" if mode==0 else "喂球",74,492,22,GRAY,s.bold)
        for k in 3:
            var length:int=[5,11,25][k]
            _segment("length"+str(length) if mode==0 else "feed"+str(k),"%d 分制"%length if mode==0 else ["手动要球","连续高球","连续快球"][k],161.+175*k,470,164,g.match_length==length if mode==0 else g.feed_style==k)
    else:
        var info:String=g.tactics.key_guide(g) if mode==3 else "最高连防   %d 球"%g.rush_best if mode==6 else "至少成功 1 球，结算可得 1 张招募券"
        _value(info,74,491,600,22,SKY,s.bold,0)
    s._txt("操作",74,548,22,GRAY,s.bold)
    for k in 3:_segment("assist"+str(k),g.assist.LABELS[k],161.+175*k,526,164,g.assist.style==k)
    var start:=_action("start",Rect2(72,599,602,78))
    s._rect(72,599,602,78,PAPER if start else LIME,9)
    s._txt("开始挑战" if mode==0 else "开始练习",103,636,32,DARK,headline)
    var detail:String="%d 分制  ·  领先 2 分"%g.match_length if mode==0 else s.NAMES[mode]
    if mode==1:detail="8 球  ·  "+("实战拦防" if g.training_defense else "多点喂球" if g.feed_style==0 else "高球练习" if g.feed_style==1 else "快球练习")
    if mode==0 and t.unsaved and not g.test_run:detail="关卡进度未写入"
    s._txt(detail,299,638,20,Color("37431b"),s.bold)
    s._rect(524,621,82,34,Color("14221524"),5)
    s._txt("START" if g.pad.active else "ENTER",565,638,19,DARK,s.digits,1)
    icon(8,636,638,29,DARK)
    for k in 4:
        var x:=73.+156*k
        var hot:=_action(["tutorial","spike_lesson","receive_lesson","approach_lesson"][k],Rect2(x,694,143,49))
        s._txt("F%d"%(k+1),x,717,19,SKY,s.digits)
        s._txt(["新手教程","扣球教学","接球教学","跑位教学"][k],x+35,716,20,LIME if hot else GRAY,s.bold)

func _cover_tools()->void:
    var id:=Roster.home_id(g.jersey)
    var x:=1098.
    s._rect(x-20.,557,466,110,Color("031328ac"),9,Color("a9d4fb35"))
    var worn:int=g.scout.wearing(g.jersey)
    var detail:="本场操控"
    if worn!=0:detail+="   /   "+g.scout.kit_name(g.jersey,worn)
    s._txt(detail,x,581,20,SKY,s.bold)
    var hot:=_action("model",Rect2(x,602,443,65))
    s._txt("%02d"%g.jersey,x,631,54,LIME,italic)
    s._txt(Roster.player_name(id),x+86,632,34,PAPER,s.bold)
    s._txt("%s   /   %d cm"%[Roster.job(id),Roster.height_cm(id)],x+209,634,21,PAPER,s.bold)
    icon(8,x+420,633,25,LIME if hot else PAPER)
    for k in 2:
        var bx:=x+224*k
        var hover:=_action(["preview","upgrade_player"][k],Rect2(bx,680,210,55))
        s._rect(bx,680,210,55,Color("24536f") if hover else GLASS,7,SKY if hover else HAIR)
        icon([11,9][k],bx+30,708,23,SKY if k==0 else LIME)
        s._txt("动作预览" if k==0 else "球员升级",bx+103,707,21,PAPER,s.bold,1)
        _value(("X" if g.pad.active else "TAB") if k==0 else "+%d"%g.growth.available(g.jersey),bx+179,707,52,19,GRAY if k==0 else LIME,s.digits)

func _lineup()->void:
    var pad:Vector2=s.origin/s.unit
    s._rect(-pad.x,758,1600+2*pad.x,142+pad.y,Color("040e1bf7"),0)
    _rule(-pad.x,758,1600+pad.x*2,HAIR)
    var in_locker:bool=g.gallery.fullscreen
    var hot:=_action("next_model" if in_locker else "roster",Rect2(42,777,154,107))
    s._rect(42,777,154,107,Color("24536f") if hot else Color("0e253c"),8,SKY if hot else HAIR)
    s._txt("下一位" if in_locker else "阵容管理",119,813,23,PAPER,s.bold,1)
    var shortcut:="A  换人" if g.pad.active else "R  换人"
    if in_locker:shortcut="RB   ›" if g.pad.active else "→  换人"
    s._txt(shortcut,119,852,19,SKY,s.bold,1)
    for i in 13:
        var slot:int=Roster.ORDER[i%6]
        var id:int=g.roster.starters[slot] if i<6 else g.roster.reserve(slot) if i<12 else 12
        var n:=Roster.number(id)
        var x:=217.+i*101.+(18. if i>=6 else 0.)+(18. if i==12 else 0.)
        if i in [6,12]:s._line(Vector2(x-12,786),Vector2(x-12,877),HAIR,2)
        var over:=_action("shirt"+str(n),Rect2(x,769,95,124))
        var mine:bool=g.jersey==n
        if mine or over:s._rect(x,769,95,124,Color("1f3540") if mine else Color("182a3f"),8,LIME if mine else SKY,2)
        portrait(n,Rect2(x+11,776,73,73))
        s._rect(x+4,825,31,25,LIME if mine else Color("0e223df2"),4)
        s._txt("%02d"%n,x+19,837,18,DARK if mine else PAPER,s.digits,1)
        s._txt(Roster.player_name(id),x+47,869,19,LIME if mine else PAPER if i<6 or over else GRAY,s.bold,1)


func _toggle(key:String,label:String,x:float,y:float,on:bool)->void:
    var hot:=_action(key,Rect2(x-6,y-24,190,48))
    s._txt(label,x,y,21,WHITE if hot else HINT,s.bold)
    s._rect(x+102,y-13,55,26,ICE if on else Color("355172"),13,WHITE if hot else Color.TRANSPARENT)
    s.draw_circle(Vector2(x+(144 if on else 115),y),9.,INK if on else WHITE,true,-1,true)

## Fit the exact value, including longer levels and effect precision.
func _value(label:String,x:float,y:float,width:float,px:int,c:Color,font:Font,align:int=1)->void:
    var extent:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    if extent>width:px=maxi(1,floori(px*width/extent))
    s._txt(label,x,y,px,c,font,align)

func _skill(i:int,left:int)->void:
    var x:=64.+430.*floori(i/4.)
    var y:=192.+105.*(i%4)
    var level:int=g.growth.level(g.jersey,i)
    var current:bool=i==g.stat_focus
    var color:Color=[GOLD,ICE,Color("86f7b7"),Color("c8acf9")][i%4]
    var flash:float=g.stat_flash/.34 if current else 0.
    panel(x,y,418,94,Color("164679") if current else Color("091e35f4"),10,color if current else LINES)
    if current:panel(x,y,15,94,color,10)
    s._txt(g.growth.STATS[i],x+24,y+23,25,WHITE,s.bold)
    _value("LV.%02d"%level,x+84,y+24,162,20,color.lerp(WHITE,flash),s.digits,0)
    s._txt(g.growth.note(i),x+398,y+23,19,HINT,s.text_font,2)
    var effect:String=g.growth.effect(i,level,g.jersey)
    var upcoming:String=g.growth.effect(i,level+1,g.jersey)
    _value(effect,x+69,y+53,99,22,color,s.bold)
    icon(8,x+133,y+54,19,HINT)
    _value("微量提升" if upcoming==effect else upcoming,x+197,y+53,100,22,WHITE,s.bold)
    s._txt("当前",x+69,y+77,16,HINT,s.text_font,1)
    s._txt("下一级",x+197,y+77,16,HINT,s.text_font,1)
    for j in 2:
        var bx:=x+264.+71.*j
        var enabled:=level>0 if j==0 else left>0
        var key:=("sub_" if j==0 else "add_")+str(i)
        var hot:bool=enabled and _action(key,Rect2(bx,y+39,61,47))
        var bg:=WHITE if hot else (GOLD if j==1 else Color("385f91")) if enabled else Color("102644")
        var fg:=INK if hot or (j==1 and enabled) else WHITE if enabled else Color("507098")
        panel(bx,y+39,61,47,bg,6,Color.TRANSPARENT if enabled else LINES)
        s._line(Vector2(bx+20,y+62),Vector2(bx+40,y+62),fg,3.4)
        if j==1:s._line(Vector2(bx+30,y+52),Vector2(bx+30,y+72),fg,3.4)

func _training()->void:
    var left:int=g.growth.available(g.jersey)
    s._txt("球员升级",66,147,39,WHITE,headline)
    var subtitle:="每位球员独立成长，等级无上限，每次加减 1 点"
    if g.growth.rank_edition:subtitle="全队八项初始 99999 级  ·  球员等级取平均值"
    elif g.growth.bonus_edition:subtitle="独立存档   /   每名球员初始 999999 点"
    s._txt(subtitle,249,148,19,HINT)
    panel(680,119,231,55,Color("2c3854"),11,Color("ffdc477d"))
    icon(9,714,147,26,GOLD)
    s._txt("训练点",741,146,21,WHITE,s.bold)
    _value(str(left),855,145,92,32,GOLD,jersey_font)
    for i in g.growth.STATS.size():_skill(i,left)
    var tip:="胜场 +2  /  负场 +1     完成训练且至少成功 1 球 +1"
    if g.growth.bonus_edition:tip="轻点加减 1 级，长按连续加减，松开后自动保存。"
    if g.growth_backup!="":tip="成长存档无法读取，保存新进度前会先备份旧档。"
    s._txt(tip,69,625,19,HINT,s.text_font)
    s._txt("弹跳同时影响扣球和拦网高度",905,625,20,ICE,s.bold,2)
    _main_action("return_lobby","返回大厅",650,"B" if g.pad.active else "ESC","自动保存" if not g.growth_write_failed else "存档写入失败")
    if not g.pad.active:
        panel(722,653,242,77,Color("071b37e6"),9)
        s._txt("WASD 选择   Enter 升级",842,674,18,WHITE,s.bold,1)
        s._txt("按减号可退还 1 点",842,705,19,GOLD,s.bold,1)

func _identity()->void:
    var n:int=g.jersey
    var id:=Roster.home_id(n)
    var showcase:bool=g.preview_action and n==9
    var x:=1419.+(1.-smoothstep(0.,.27,g.stage_time))*21.
    s._rect(x-128,126,256,535,Color("061629ed"),10,Color("6c9bca75"))
    panel(x-121,126,242,5,GOLD,2)
    s.draw_texture_rect(HOME,Rect2(x-95,146,40,40),false)
    var sub:bool=n!=18 and id!=g.roster.starters[g.active]
    var identity:="农林  /  LV.%02d"%g.growth.player_level(n)
    if sub and not g.upgrading:
        identity="替补  /  LV.%02d"%g.growth.player_level(n) if g.growth.rank_edition else "替补 · 开赛首发"
    _value(identity,x+26,166,153,21,ICE,s.bold)
    s._txt("%02d"%n,x-2,240,119,WHITE,italic,1)
    s._txt(Roster.player_name(id),x,322,35,WHITE,headline,1)
    s._txt("%s   /   %d cm"%[Roster.job(id),Roster.height_cm(id)],x,367,24,GOLD,s.bold,1)
    _rule(x-104,396,208)
    for i in 4:
        var y:=425.+i*38
        var rating:=Roster.rating(id,i)
        var tone:Color=[GOLD,ICE,Color("8af0ba"),Color("c8acf9")][i]
        s._txt(g.growth.STATS[i],x-103,y,20,WHITE,s.bold)
        panel(x-47,y-5,103,11,Color("2a4872"),3)
        panel(x-47,y-5,1.03*rating,11,tone,3)
        s._txt(str(rating),x+101,y,24,tone,jersey_font,2)
    _rule(x-104,566,208)
    if showcase:
        s._txt(g.SPIKE_LABELS[g.preview_index()],x,586,20,WHITE,s.bold,1)
        _segment("next_stroke","%d / 5   下一动作"%(g.preview_index()+1),x-105,605,210,false)
    elif not g.upgrading:
        var over:=_action("upgrade_player",Rect2(x-111,584,222,56))
        panel(x-111,584,222,56,Color("2e5391") if over else Color("193f71"),11,GOLD if over else Color("92cbff80"))
        icon(9,x-79,612,25,GOLD)
        s._txt("球员升级",x-15,611,21,WHITE,s.bold,1)
        _value(("Y" if g.pad.active else "U") if g.growth.available(n)==0 else "+%d"%g.growth.available(n),x+67,611,67,22,GOLD,s.digits)
    else:
        s._txt("基础属性   /   100",x,596,20,HINT,s.bold,1)
        _value("已分配  %d 点"%g.growth.spent(n),x,630,216,20,GOLD,s.bold)
    if g.pad.active:
        panel(745,682,535,48,Color("071b37e6"),9)
        var hint:="十字键选择    A 每次加减 1 点    B 返回" if g.upgrading else "十字键选择    A 确认    B 返回    右摇杆旋转"
        s._txt(hint,1012,706,21,WHITE,s.bold,1)
    elif not g.preview_action and not g.upgrading:
        var hint:="左右键切换  ·  拖动旋转"
        if not g.upgrading:
            hint=["装备","全身","半身","面部"][g.portrait_focus+2]+"  /  滚轮切换视角  ·  拖动旋转  ·  左右键换人"
        s._txt(hint,1020,704,19,Color("d8ebff"),s.bold,1)
    var hot:=_action("preview",Rect2(1306,679,229,55))
    panel(1306,679,229,55,Color("193f71") if hot else Color("071b37d9"),10,ICE if hot else LINES)
    icon(11,1340,707,26,ICE)
    s._txt("球员特写" if g.preview_action else "动作预览",1406,706,21,WHITE,s.bold,1)
    s._txt("X" if g.pad.active else "TAB",1491,707,18,HINT,s.digits,1)

const LineupBoard=preload("res://ui/lineup_board.gd")

func draw_roster()->void:
    LineupBoard.new().render(self)


# The only static posters are the three original home kits. Keep the
# actual selected athlete on stage for substitutes and customized kits.
func poster()->Texture2D:
    if g.upgrading or g.model_view or g.preview_action or g.scout.wearing(g.jersey)!=0:return null
    return POSTERS.get(g.jersey)

func draw_lobby()->void:
    if g.gallery.fullscreen:
        g.gallery.render(s)
        return
    var extent:=Rect2(-s.origin/s.unit,s.size/s.unit)
    var live:bool=g.upgrading or g.model_view or g.preview_action
    var cover:=poster()
    if not cover:
        s.draw_texture_rect(wash,extent,false)
        s.draw_texture_rect(vignette,extent,false)
        s.draw_texture_rect(floor_fade,Rect2(extent.position,Vector2(extent.size.y,extent.size.x)),false,WHITE,true)
    else:
        s.draw_rect(extent,DARK)
        var offset:=0. if g.jersey==9 else 91.
        s.draw_texture_rect(cover,Rect2(0,offset,1600,900),false)
    if not live:s.draw_texture_rect(shade,Rect2(0,0,900,1600),false,Color.WHITE,true)
    if g.upgrading:_training()
    else:_modes_content()
    if live:_identity()
    else:_cover_tools()
    _lineup()
    _header()


