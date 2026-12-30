extends Control
## Resolution-independent game overlay, using native Chinese font fallbacks.
const WHITE=Color("f7fbff")
const MUTED=Color("a5bbd3")
const SOFT=Color("6d8ba9")
const INK=Color("091b34")
const YELLOW=Color("deff44")
const CYAN=Color("68e5ff")
const RED=Color("ff7162")
const BLUE=Color("1d75ed")
const PANEL=Color("102943")
const NAMES=["6V6 比赛","自由扣球","接发球","二传战术","拦网","鱼跃救球","极限连防"]
const EXPLAIN=[
    "暂停可换人，先得目标分且领先两分获胜。",
    "先跑位，等队友托球。自由起跳，挥臂打向空当。",
    "预判发球方向，移到球后方，左键并臂垫球。",
    "滚轮选线，右键喂球。跑到蓝圈，再按右键托球。",
    "跟随对方攻手，按 {block} 起跳，用双手封住线路。",
    "冲向低球，按 {dive} 向来球方向伸手扑救。",
    "低球连续来袭，三次漏球后结算成绩。"
]
const KEYS=[
    ["W A S D","移动，也可用方向键","Shift","冲刺"],
    ["空格","起跳","左键","地面垫球 / 空中扣球"],
    ["右键","二传 / 空中轻吊","dive","鱼跃救球"],
    ["block","起跳拦网","call","向队友要球"],
    ["cut","侧旋扣球 / 侧旋发球","power","大力扣球"],
    ["view","切换第一人称和全场","replay","回放上一球"],
    ["switch","切到推荐队友，也可按中键","暂停 1–6","按号位切换操控球员"],
    ["F11","全屏","M","音效"],
    ["Tab","按键提示","Esc","暂停 / 返回"]
]
var g
var pad_help=preload("res://ui/pad_help.gd").new()
var bold:=SystemFont.new()
var text_font:=SystemFont.new()
var digits:=SystemFont.new()
var hitboxes:Dictionary={}
var selected:=""
var origin:=Vector2.ZERO
var unit:=1.
var lobby=preload("res://ui/lobby.gd").new()
var schedule=preload("res://ui/schedule.gd").new()
var cup_board=preload("res://ui/clutch_board.gd").new()
var plan_hud=preload("res://ui/plan_overlay.gd").new()
var swing_hud=preload("res://ui/swing_meter.gd").new()
var bottom_fade:GradientTexture1D
var state:=""
var training=preload("res://tutorial_overlay.gd").new()
var set_hud=preload("res://setter_overlay.gd").new()
var call_hud=preload("res://ui/call_overlay.gd").new()
var focus_panel=preload("res://ui/focus_panel.gd").new()
var route_hud=preload("res://approach_overlay.gd").new()

func _ready()->void:
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    bold.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","DengXian","SimHei","PingFang SC","Hiragino Sans GB","Heiti SC"])
    bold.font_weight=700
    text_font.font_names=bold.font_names
    digits.font_names=PackedStringArray(["Bahnschrift","Arial","Microsoft YaHei UI","Helvetica Neue","PingFang SC"])
    digits.font_weight=700
    lobby.setup(self)
    bottom_fade=_gradient([.0,.14,.26,.52,.82,1.],[Color("041223db"),Color("081a2b51"),Color("0c172400"),Color("0c172400"),Color("091b3266"),Color("041426f5")])

func _gradient(offsets:Array,colors:Array)->GradientTexture1D:
    var t:=GradientTexture1D.new()
    var grad:=Gradient.new()
    grad.offsets=PackedFloat32Array(offsets)
    grad.colors=PackedColorArray(colors)
    t.gradient=grad
    t.width=512
    return t

func hit(where:Vector2)->String:
    var point:=(where-origin)/unit
    for name_id in hitboxes:
        if hitboxes[name_id].has_point(point):return name_id
    return ""

func update_cursor(where:Vector2)->void:
    selected=hit(where)
    if g.pause_panel=="clutch" and selected in ["clutch_a","clutch_b"]:
        g.clutch.pick=int(selected=="clutch_b")
    if not g.test_run:
        Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if selected!="" else Input.CURSOR_ARROW)

func _rect(x:float,y:float,w:float,h:float,c:Color,r:float=7.,border:Color=Color.TRANSPARENT,thick:int=1)->void:
    if r<=0 and border.a==0:
        draw_rect(Rect2(x,y,w,h),c)
        return
    var style:=StyleBoxFlat.new()
    style.bg_color=c
    style.set_corner_radius_all(int(r))
    if border.a>0:
        style.set_border_width_all(thick)
        style.border_color=border
    draw_style_box(style,Rect2(x,y,w,h))

func _txt(s:String,x:float,y:float,px:int=24,c:Color=WHITE,f:Font=null,align:int=0)->void:
    var font:Font=f if f!=null else text_font
    var width:float=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    var left:=x if align==0 else (x-.5*width if align==1 else x-width)
    var base:=y+(font.get_ascent(px)-font.get_descent(px))*.5
    draw_string(font,Vector2(roundf(left),roundf(base)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _backed(s:String,x:float,y:float,px:int,c:Color=WHITE)->void:
    var w:=bold.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
    var at:=Vector2(x-w*.5,y+(bold.get_ascent(px)-bold.get_descent(px))*.5)
    draw_string_outline(bold,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("041527d9"))
    draw_string(bold,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _button(key:String,s:String,x:float,y:float,w:float,h:float,on:bool=false,hot:bool=false,px:int=22)->void:
    var over:=selected==key
    var bg:=Color("294769") if over else Color("193451e8")
    if hot:bg=Color("ffea80") if over else YELLOW
    elif on:bg=Color("1951a6") if over else Color("17457c")
    var edge:=Color("336087") if not hot else Color.TRANSPARENT
    if on and not hot:edge=CYAN
    if over and not hot:edge=WHITE
    lobby.panel(x,y,w,h,bg,h*.16,edge)
    _txt(s,x+w*.5,y+h*.5,px,INK if hot else (CYAN if on else WHITE),bold,1)
    hitboxes[key]=Rect2(x,y,w,h)

func _line(a:Vector2,b:Vector2,c:Color,width:float=1.)->void:
    draw_line(a,b,c,width,true)

func _draw()->void:
    if not g or not g.scene_alive:return
    hitboxes.clear()
    unit=minf(size.x/1600.,size.y/900.)
    origin=(size-Vector2(1600,900)*unit)*.5
    draw_set_transform(origin,0,Vector2.ONE*unit)
    if g.online_active:
        g.online.draw(self)
        return
    if g.phase=="menu" and g.pause_panel=="clutch":
        cup_board.render(self,g)
        g.pad.draw_focus(self)
        return
    if g.phase=="menu" and g.pause_panel=="tour":
        schedule.render(self,g.tour)
        return
    if g.phase=="menu" and g.market.page!="":
        g.market.render(self)
        g.pad.draw_focus(self)
        return
    if g.phase=="menu":
        lobby.draw_lobby()
    elif g.learning:
        training.render(self,g,g.tutorial)
    elif g.replaying:
        _replay()
    elif g.phase=="end":
        _result()
    else:_match()
    if not g.paused_play and not g.replaying and g.phase in ["live","dead"]:
        if not g.view.point_cam.between_points(g):g.spike_meter.draw(self)
    if g.paused_play or g.pause_panel!="":
        hitboxes.clear()
        _dialog()

    g.pad.draw_focus(self)
    if not g.writer.conflicts.is_empty() and g.phase in ["end","menu"] and not g.replaying:
        var top:=9. if g.phase=="end" else 102.
        _rect(488,top,624,44,Color("561629fc"),9)
        _txt("其他窗口已更新存档，本窗口未保存。请重新打开游戏。",800,top+21.,21,WHITE,bold,1)

func _key(action:String)->String:
    return g.pad.label(action) if g.pad.active else g.bindings.label(action)

func _hint(text:String)->String:
    return g.pad.hint(text) if g.pad.active else text

func _explain()->String:
    return _hint(_explain_mode())

func _explain_mode()->String:
    if g.assist.normal:
        match g.current_mode:
            1:return "松开方向键跟跑，左键要球。空格起跳，自己选时机扣球。"
            2:return "自动跑到球后，等球落到腰前，点左键垫球。"
            3:return "滚轮选线，右键喂球。松开方向键跟跑，到额前再按右键。"
            4:return "左键喂球，自动跟步。看准对方挥臂时机，按 %s 拦网。"%_key("block")
            5,6:return "松开方向键追球，左键垫球。遇到低球按 %s 鱼跃。"%_key("dive")
    if g.assist.enabled and g.current_mode==3:return "滚轮选线，点一次右键。队友起跳击中球就算配合成功。"
    if g.assist.enabled and g.current_mode==4:return "提前按 %s，跟步起跳封网。反向移动可自己选线。"%_key("block")
    if g.assist.enabled and g.current_mode==1:return "单击自动扣球。按住左键要球，起跳后看提示松手。"
    if g.assist.enabled and g.current_mode==0:return "按住左键接球。进攻时按住左键，空中松手选打法。"
    return EXPLAIN[g.current_mode].format({"block":_key("block"),"dive":_key("dive")})


func _dialog()->void:
    draw_rect(Rect2(-origin/unit,size/unit),Color("021025be"))
    if g.pause_panel=="roster":
        lobby.draw_roster()
    elif g.pause_panel=="gamepad" or (g.pause_panel=="help" and g.pad.active):
        pad_help.render(self,g.pause_panel=="gamepad")
    elif g.pause_panel=="help":
        _rect(277,61,1046,778,Color("071b3bfc"),4,Color("456782"))
        lobby.panel(277,61,1046,5,CYAN,2)
        _txt("操作说明",335,124,37,WHITE,lobby.headline)
        _button("dismiss","返回",1131,97,129,54)
        var mode_help:String=[
            "一键击球　单击自动扣。按住左键，空中早松平打、高点重扣、晚松轻打。",
            "辅助跑位　松开方向键跟跑，空格起跳。自己选择提前抢拍、追高或等球下坠。",
            "手动操作　自己跑位、起跳和击球。空中用鼠标调整黄圈，左键扣球。"
        ][g.assist.style]
        _txt(mode_help,336,181,22,CYAN,bold)
        _txt("二传选线    "+g.tactics.key_guide(g),336,219,20,WHITE,bold)
        for i in KEYS.size():
            var k:Array=KEYS[i]
            var y:=268.+i*51
            for j in 2:
                var x:=333.+j*470
                _rect(x,y-20,118,41,Color("234360"),6)
                _txt(g.bindings.label(k[j*2]),x+59,y,21,YELLOW,bold,1)
                _txt(k[j*2+1],x+141,y,21,WHITE)
        _txt("单机发球或进攻时，滚轮或 1 / 2 / 3 选左中右，移动鼠标接管。右键轻吊。",334,739,20,MUTED)
        _txt("防扣用 7 / 8 / 9 切前压、均衡、沉底。H 换操作模式，后排请在三米线后起跳。",334,777,20,MUTED)
    elif g.pause_panel=="bindings":
        var b=g.bindings
        _rect(322,111,956,678,Color("071b3bfc"),4,Color("456782"))
        lobby.panel(322,111,956,5,CYAN,2)
        _txt("自定义按键",388,182,37,WHITE,lobby.headline)
        _button("defaults","恢复默认",886,155,162,54)
        _button("settings","完成",1064,155,149,54,false,true)
        _txt("点击键帽，再按字母、数字、F5 至 F10 或 F12。按 Esc 取消。",389,255,22,MUTED)
        var i:=0
        for action in b.DEFAULTS:
            var x:=390.+float(i%2)*439.
            var y:=308.+floorf(i*.5)*82.
            var waiting:bool=b.pending==action
            _txt(b.LABELS[action],x,y+30,23,WHITE,bold)
            _button("bind_"+action,"请按键" if waiting else b.label(action),x+223,y,155,60,false,waiting,24)
            i+=1
        _line(Vector2(389,651),Vector2(1212,651),Color("32536e"),1)
        var info:String="WASD 或方向键移动、Shift 冲刺、空格起跳及菜单快捷键固定。"
        if b.pending!="":info="正在设置「%s」，请按新键"%b.LABELS[b.pending]
        _txt(b.note if b.note!="" else info,389,708,23,YELLOW if b.pending!="" else CYAN,bold)
    elif g.pause_panel=="settings":
        g.preferences.draw(self)
    elif g.control.enabled(g):
        focus_panel.pause(self,g)
    else:
        lobby.panel(516,136,568,630,Color("071b3bfc"),47,Color("456782"))
        lobby.panel(563,136,521,6,YELLOW,2)
        _txt("教程暂停" if g.learning else ("比赛暂停" if g.mode=="match" else "练习暂停"),800,206,38,WHITE,lobby.headline,1)
        if g.pad.unplugged:_txt("手柄已断开，重新连接或按 Esc 继续",800,243,18,YELLOW,bold,1)
        var actions:=["resume","help","settings","start","back","exit"]
        var labels:=["继续","操作说明","设置","重练本节" if g.learning else "重新开始","返回大厅","退出游戏"]
        if not g.learning and g.mode=="match":
            actions.insert(1,"roster")
            labels.insert(1,"阵容换人")
        for i in actions.size():
            _button(actions[i],labels[i],597,266+i*450./actions.size(),406,55,false,i==0,22)

func _map_pos(v:Vector3)->Vector2:
    return Vector2(1463.+clampf(v.x,-5.,5.)*13.8,174.+clampf(v.z,-10.,10.)*12.35)

func _map()->void:
    if plan_hud.reception(self,g):
        plan_hud.cues(self,g,true)
        return
    _rect(1380,34,166,281,Color("071a31d6"),8,Color("8daecc96"))
    _rect(1401,63,124,222,Color("17476a"),0,Color("aac8e7"))
    plan_hud.zones(self,g)
    for z in [-3.,3.]:_line(Vector2(1401,174+z*12.35),Vector2(1525,174+z*12.35),Color("8dafca"),1)
    _line(Vector2(1396,174),Vector2(1530,174),WHITE,2)
    if g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty!="spike":
        draw_arc(_map_pos(g.cpu.stance),7,0,TAU,20,CYAN,1.8,true)
    for p in g.athletes:
        if not p.visible:continue
        var at:=_map_pos(p.position)
        if p==g.human:
            draw_circle(at,7.8,INK)
            draw_circle(at,6.6,YELLOW)
            draw_circle(at,2.,INK)
        else:
            draw_circle(at,5.4,INK)
            draw_circle(at,4.5,RED if p.team==1 else CYAN)
    if g.impact.landed(g):
        var at_floor:=_map_pos(g.last_floor)
        draw_arc(at_floor,8.,0,TAU,32,YELLOW if g.winner==0 else RED,2.6,true)
    var point:=_map_pos(g.ball.position)
    draw_circle(point,5.9,INK)
    draw_circle(point,4.6,WHITE)
    if g.view.pointer!=Vector3.INF:
        var indicated:Vector3=g.view.pointer if g.view.aim_valid else g.view.warning_mark.position
        draw_arc(_map_pos(indicated),6.,0,TAU,24,YELLOW if g.view.aim_valid else RED,2.5,true)
    _txt("对方",1463,49,15,MUTED,bold,1)
    _txt("我方",1463,299,15,MUTED,bold,1)
    plan_hud.cues(self,g,false)

func _score()->void:
    if g.mode=="match":
        lobby.panel(43,34,463,65,Color("05132cf7"),13)
        lobby.panel(43,34,135,65,Color("1353c5"),13)
        lobby.panel(320,34,186,65,Color("b51f3c"),13)
        draw_texture_rect(lobby.HOME,Rect2(57,41,51,51),false)
        draw_texture_rect(g.tour.crest(g.court_stage()),Rect2(442,35,62,62),false)
        _txt("农林",136,66,23,WHITE,bold,1)
        _txt(g.tour.opponent(g.court_stage()),390,66,21,WHITE,bold,1)
        _txt("%02d"%g.score[0],209,65,43,CYAN,lobby.jersey_font,1)
        _txt(":",246,62,28,MUTED,digits,1)
        _txt("%02d"%g.score[1],285,65,43,WHITE,lobby.jersey_font,1)
        lobby.panel(56,99,431,36,Color("05132ceb"),7)
        lobby.icon(15,85,117,21,YELLOW)
        _txt("%s发球    /    %d 分制"%["我方" if g.serving_side==0 else "对方",g.goal],109,117,18,WHITE,bold)
        _txt(g.clutch.opening_note() if g.clutch.playing else "第 %d 关   ·   %s"%[g.tour.stage+1,g.tour.city(g.tour.stage)],463,117,18,CYAN,bold,2)
    else:
        lobby.panel(44,34,334,99,Color("061831ea"),17,Color("8faec478"))
        lobby.panel(61,34,317,4,CYAN,1)
        _txt(NAMES[g.current_mode],72,66,26,WHITE,lobby.headline)
        _txt("成功 %d"%g.successes,67,107,21,CYAN,bold)
        var number:=clampi(g.attempts+int(g.phase!="dead"),1,8)
        _txt("剩余 %d 次"%g.lives if g.mode=="rush" else "第 %d / 8 球"%number,355,107,19,MUTED,bold,2)

func _world(where:Vector3)->Vector2:
    return (g.view.camera.unproject_position(where)-origin)/unit

var guide=preload("res://ui/ball_guide.gd").new()

func _track_ball()->void:
    guide.track(self)

func _aim()->void:
    guide.reticle(self)

func _prompt(play:Dictionary)->void:
    if swing_hud.render(self,g):return
    var label:=""
    var key:=""
    var time_left:float=g.cpu.arrival-g.clock
    var time:=.0
    var duration:=.57
    var advice:=""
    var gap:=0.
    var now:=false
    var aim:Vector3=g.cpu.stance
    var p=g.human
    if g.serving():
        if g.phase=="ready":
            label="按住蓄力发球"
            key="左键"
            advice="移动鼠标瞄准  ·  松开锁定力度"
        else:
            label="蓄力  %d%%"%roundi(g.charge*100)
            key="发球"
            now=g.charge>.55
            time=g.charge
    elif g.phase=="ready":
        if g.mode=="spike":
            label="一键扣球" if g.assist.enabled else ("要球" if g.feed_style==0 else "提前要球")
            key="左键"
            if g.assist.enabled:advice="单击自动扣球   ·   按住左键，空中松手选打法"
            else:advice="WASD 自由跑位  ·  到位后要球" if g.feed_style==0 else "先跑位  ·  二传会自动喂球"
        elif g.assist.normal and g.mode in ["receive","dive","rush"]:
            label="准备接球"
            advice="松开方向键跟跑  ·  左键垫球，低球按 %s 鱼跃"%_key("dive")
        elif g.assist.normal and g.mode=="block":
            key="左键"
            label="喂球"
            advice="松开方向键跟步  ·  按 %s 起跳拦网"%_key("block")
        elif g.assist.normal and g.mode=="set":
            key="左键"
            label="喂球"
            advice="自动跑位  ·  来球到额前点右键托球"
        elif g.assist.enabled and g.mode=="block":
            key=_key("block")
            label="开始拦网"
            advice="提前按一次，跟步起跳  ·  也可先用左键喂球"
        elif g.assist.enabled and g.mode in ["receive","dive","rush"]:
            key="左键"
            label="按住准备接球"
            advice="近球自动补位  ·  远球跟蓝圈跑"
        elif g.mode!="match":label=_explain()
        else:
            label="我方发球" if g.serving_side==0 else "准备接发"
            if not g.completed_training and g.matches<3 or g.preferences.guide==2:
                if g.serving_side==0:
                    if g.assist.enabled:advice="单击要球扣杀   ·   按住左键，空中松手选打法"
                    else:advice="出现蓝圈后按 %s 要球，空格起跳"%_key("call")
                elif g.assist.enabled:
                    key="左键"
                    label="按住准备接发"
                    advice="近球自动补位，远球跟蓝圈跑"
                else:advice="跟到蓝圈，球到腰前点左键"
    elif g.phase=="live" and g.clock<g.feedback_until and not g.focus:
        if g.last_touch==g.active:
            if g.last_kind=="spike" and g.spike_meter.is_active():return
            if g.last_kind=="block" and g.impact.age(g)<.64:return
        label=g.feedback
    elif g.phase=="live" and p.blocking:
        label="双手封网"
    elif g.phase=="live" and (g.focus or p.airborne and g.cpu.receiver==g.active):
        label="挥臂扣球" if p.action=="" else "轻吊" if p.action=="tip" else "挥臂中"
        key="左键" if p.action=="" else ""
        time=clampf(1.-(time_left-.136)/.4,.0,1.)
        now=time_left>.065 and time_left<.19
        advice="鼠标瞄准    右键轻吊    %s 侧旋    %s 大力"%[_key("cut"),_key("power")]
        if g.assist.normal and p.action=="" and not p.swung_this_jump:
            var timing:String=g.assist.timing_hint(g)
            if timing!="":label=timing
            now=time_left>=g.Timing.CLOSE and time_left<=g.Timing.OPEN
            if time_left<g.Timing.CLOSE:key=""
        elif g.assist.normal and p.swung_this_jump and p.action=="":
            return
    elif g.phase=="live" and (g.cpu.receiver==g.active or g.active in g.cpu.wall) and time_left>-.16:
        var task:String=g.cpu.duty
        var block_lead:=.0
        if g.active in g.cpu.wall:
            task="block"
            block_lead=g.cpu.block_lead(g.human)
            time_left=g.cpu.wall_at-g.clock
            aim=g.cpu.assignments[g.active]
        var map:Dictionary={"dig":["左键","并臂垫球",.117],"dive":[_key("dive"),"鱼跃救球",.232],"spike":["空格","起跳",.465+p.hang_extra],"set":["右键","二传",.12],"block":[_key("block"),"起跳拦网",block_lead]}
        if task in map:
            var sub:Array=map[task]
            key=sub[0]
            label=sub[1]
            var eta:float=time_left-sub[2]
            time=clampf(1.-eta/.74,.0,1.)
            now=eta<.064 and eta>-.081
            var v:Vector3=aim-p.position
            gap=Vector2(v.x,v.z).length()
            var keys:=""
            if absf(v.z)>.18:keys="W" if v.z<0 else "S"
            if absf(v.x)>.18:keys+=(" + " if keys!="" else "")+("A" if v.x<0 else "D")
            advice="%s    %.1f m"%[_hint(keys),gap] if keys!="" else "已进入触球范围"
            if g.assist.normal and p.prep>=0.:
                key=""
                label="起跳中"
                advice="空中点左键扣球或右键轻吊" if not p.blocking else "双手封网"
                now=false
            elif g.assist.normal:
                if gap>.32:
                    advice="自动跟跑  ·  距目标 %.1f m"%gap if p.guided_step else "松开方向键跟跑"
                elif task=="spike":advice="空格起跳  ·  左键扣球或 %s 重扣"%_key("power")
                else:advice="脚步到位  ·  看准时机出手"
            if now:label="现在"+label
    elif g.phase=="live" and g.cpu.duty=="set" and g.cpu.receiver<6 and g.cpu.receiver!=g.active and g.jersey!=18:
        label="要球后跑位" if not g.pass_call else "已要球  ·  继续跑位"
        key=_key("call") if not g.pass_call else ""
    if g.assist.enabled and (g.phase in ["toss","ready"]) and not g.serving() and (g.serving_side==1 or g.mode in ["receive","rush","dive"]) and g.mode!="block":
        key="左键" if not g.assist.down else ""
        label="准备接球" if g.assist.down else "按住准备接球"
        advice="看准蓝圈  ·  近球自动补位，远球自己跑"
    var auto_action:bool=g.assist.enabled and g.assist.relevant(g)
    if auto_action and g.assist.strike!="":
        label="准备挥臂" if g.cpu.duty=="spike" else "准备接球"
        key=""
        now=true
        if g.assist.needs_run:
            label="快追蓝圈"
        elif g.assist.stepped:
            advice="保持按住  ·  低球自动扑救" if g.cpu.duty=="dive" else ("自动调整脚步  ·  等待触球" if gap>.25 else "站位合适  ·  等待触球")
        else:
            advice="鼠标瞄准    右键轻吊    %s 侧旋    %s 大力"%[_key("cut"),_key("power")] if g.focus else "稳住位置  ·  已准备好动作"
    elif auto_action and g.cpu.duty=="spike" and not g.assist.performed and not g.human.airborne and g.human.action=="":
        key="左键"
        label="准备起跳扣球" if not g.assist.jump_queued else "准备挥臂"
        if gap<.32:advice="位置合适  ·  现在就能按下左键"
    elif auto_action and g.cpu.duty in ["dig","dive","set"] and not g.assist.performed:
        key="左键"
        label="按住准备接球" if g.cpu.duty!="set" else "按住准备二传"
        if gap<1.7:advice="近球自动补位  ·  可提前按住"
    var target:Vector3=g.approach_target()
    if target.is_finite() and not p.airborne and p.prep<0.:
        var away:bool=Vector2(target.x-p.position.x,target.z-p.position.z).length()>.32
        if g.assist.enabled and not g.learning:
            var queued:bool=g.assist.run_style!="" or g.assist.strike!="" or g.assist.jump_queued
            now=not queued
            if g.approach_pending():time=.0
            key="" if queued else "左键"
            label="一键扣球" if g.mode=="spike" else "要球扣杀"
            advice="按住左键，空中松手选打法   ·   %s 重扣   ·   右键轻吊"%_key("power")
            if queued:
                label="助跑中" if away else "准备起跳"
                var style:String=g.assist.strike if g.assist.strike!="" else g.assist.run_style
                var move:String={"power":"重扣","cut":"切扣","alt":"轻吊"}.get(style,"扣球")
                advice="已选%s  ·  松开方向键自动跟进  ·  空中用鼠标瞄准"%move
                if g.assist.swing.held:advice="起跳后松开{held}    早松打深  ·  高点重扣  ·  晚松轻打"
                if g.assist.needs_run:
                    label="手动跑位中"
                    advice="松开方向键，继续自动助跑"
            elif g.feed_style!=0 and g.mode=="spike" and g.phase=="ready":
                advice="点一下自动助跑  ·  %.1f 秒后传出"%maxf(.0,1.95-g.phase_time)
        elif g.assist.normal and g.approach_pending():
            time=.0
            now=not away
            if g.mode=="spike":
                key="左键"
                label="要球" if g.feed_style==0 else "提前要球"
                advice="松开方向键跟跑  ·  要球后按空格起跳" if away else "空格起跳  ·  自己选时机挥臂"
                if g.feed_style!=0:advice="%.1f 秒后自动传球  ·  空格起跳"%maxf(.0,1.95-g.phase_time)
            else:
                key=_key("call") if not g.pass_call else ""
                label="向二传要球" if not g.pass_call else "已要球"
                advice="松开方向键跟跑  ·  二传出手后按空格起跳"
        elif g.approach_pending():
            time=.0
            now=not away
            if g.mode=="spike":
                key="左键"
                label="要球"
                if g.feed_style==0:advice="先向蓝圈助跑，二传会把球送到那里" if away else "要球后按空格起跳"
                else:advice="连续喂球  ·  %.1f 秒后传出"%maxf(.0,1.95-g.phase_time)
            else:
                key=_key("call") if not g.pass_call else ""
                label="向二传要球" if not g.pass_call else "已要球"
                advice="先往蓝圈跑，二传还没出手" if away else "等二传出手  ·  根据球路微调"
        elif away and not g.assist.normal:
            key="Shift" if Vector2(target.x-p.position.x,target.z-p.position.z).length()>2.25 else ""
            label="跑向蓝圈"
            advice="赶到球下方，空格起跳"
            now=false
    if not play.is_empty() and play.stage=="run" and play.setter!=g.active and not p.airborne and p.prep<0.:
        if play.hitter==g.active:
            if g.assist.enabled:
                if label=="要球扣杀":label="跑位扣球"
            else:
                key=""
                label="准备起跳" if p.position.distance_to(play.foot)<=.32 else "跑向蓝圈"
                advice="松开方向键跟跑  ·  二传出手后按空格起跳" if g.assist.normal else "二传出手后按空格起跳  ·  左键扣球"
        elif target.is_finite():
            key="" if g.pass_call else _key("call")
            label=("掩护跑位" if play.decoy==g.active else "保护攻手") if g.pass_call else "主动要球"
            advice="向蓝圈跑  ·  牵制对方拦网" if play.decoy==g.active else "保护攻手  ·  留意拦回球"
            now=false
    var for_me:bool=not g.tactics.waiting(g) or g.tactics.hitter==g.active
    if not for_me and g.mode=="match" and g.tactics.team==0 and g.pass_call and g.approach_pending() and g.tactics.hitter>=0:
        # The previous strike panel can still be fading during a fast
        # block recovery. The setter's actual choice outranks a held key.
        var backup:bool=g.active!=g.tactics.decoy
        var other:int=g.athletes[g.tactics.hitter].number()
        label="保护攻手" if backup else "掩护跑位"
        key=""
        now=false
        advice=("连续被拦  ·  转移给 %02d 号" if g.tactics.reason=="连续被拦换点" else "二传选择 %02d 号")%other
        advice+="    留意拦回球" if backup else "    牵制前排拦网"
    if for_me and g.assist.enabled and not g.learning and not p.airborne and g.assist.swing.held and g.phase=="live" and not g.assist.needs_run:
        advice="起跳后松开{held}    早松打深  ·  高点重扣  ·  晚松轻打"
    if g.focus and g.impact.age(g)>.3 and g.pending_shot_style()=="power":
        advice="鼠标调方向和下压角度"
    if g.assist.enabled and g.phase=="live" and g.active in g.cpu.wall and not p.airborne and p.prep<.0:
        key="" if g.assist.block_queued else _key("block")
        label="跟步封网" if g.assist.block_queued else "移动拦网"
        now=true
        advice="反向移动可以改站位" if g.assist.block_queued else "提前按一次，自动跟步并起跳"
    if g.mode=="match" and g.phase=="ready" and g.serving_side==1 and g.preferences.guide>0:
        if g.reception.passes(p):
            label="自由人接发" if p.shirt_id==12 else "准备一传"
            key="左键"
            advice="等对手出手，按住接球" if g.assist.enabled else "移到球后，迎球并臂垫起"
        elif p.shirt_id==1:
            key="右键"
            label="二传准备插上" if p.zone in [1,5,6] else "准备二传"
            advice="发球后松开方向键，自动跑向传球点" if g.assist.enabled or g.assist.normal else "对手发球后，向网前二、三号位之间移动"
        else:
            key=""
            label="准备快攻" if p.zone in [2,3,4] and p.uid in [2,5] else "准备接应"
            advice="让开一传路线，发球后再启动"
    if label=="":return
    if g.pad.active:
        if key in ["左键","右键","空格","Shift"]:
            key=g.pad.label({"左键":"main","右键":"alt","空格":"jump","Shift":"sprint"}[key])
        advice=_hint(advice)
    advice=advice.replace("{held}",g.assist.swing.release_key())
    var width:=clampf(bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+154.,288.,811.)
    var x:float=800.-width*.5
    var anchor:=800.
    if g.focus or g.serving():
        anchor=555. if g.focus else 800.
        if g.focus:x=anchor-width*.5
    var hot:=CYAN if now else (YELLOW if g.focus else WHITE)
    var top:=34. if g.third_person and g.mode=="match" and g.phase in ["ready","toss"] else 692.
    _rect(x,top,width,65,Color("03162ee9"),10,hot if now else Color("deefff77"),2 if now else 1)
    if key!="":
        _rect(x+13,top+12,76,40,hot,6)
        _txt(key,x+51,top+32,21,INK,bold,1)
    _txt(label,anchor+(40. if key!="" else .0),top+32,24,hot,bold,1)
    if g.assist.normal and p.airborne and not p.swung_this_jump and not p.blocking and g.cpu.receiver==g.active and g.cpu.duty=="spike" and g.phase=="live":
        _timing_strip(anchor,time_left)
    elif time>.0:_rect(x+7,top+59,(width-14.)*time,5,CYAN if now else YELLOW,2)
    if advice!="" and g.preferences.guide>0:_backed(advice,800 if not g.focus else 555,top+98,21,WHITE)

func _timing_strip(anchor:float,lead:float)->void:
    var t=g.Timing
    var left:=anchor-184.
    var edges:=[t.OPEN,t.HIGH_START,t.DROP_START,t.CLOSE]
    var scale_x:float=368./(t.OPEN-t.CLOSE)
    _rect(left-6,628,380,54,Color("03162eef"),7)
    for k in 3:
        var a:float=left+(t.OPEN-edges[k])*scale_x
        var w:float=(edges[k]-edges[k+1])*scale_x
        var active:bool=lead>=t.CLOSE and lead<=t.OPEN and t.window(lead)==[t.EARLY,t.HIGH,t.DROP][k]
        var accent:Color=[CYAN,YELLOW,Color("ff9668")][k]
        _rect(a+1,634,w-2,41,accent if active else Color("193553"),4)
        _txt(["抢拍","追高","下坠"][k],a+w*.5,654,21,INK if active else accent,bold,1)
    var cursor:float=left+clampf((t.OPEN-lead)*scale_x,.0,368.)
    _rect(cursor-3,626,6,12,WHITE,2)
    _rect(cursor-3,671,6,12,WHITE,2)

func _radar()->void:
    if not g.impact.blocking_hit or g.spike_meter.is_active():return
    var t:float=g.impact.age(g)
    if t<.0 or t>1.25 or g.focus:return
    var color:=CYAN
    var x:=44.-28.*(1.-smoothstep(.0,.098,t))
    var a:=1.-smoothstep(.99,1.25,t)
    _rect(x,146,265,65,Color(.016,.07,.154,.94*a),8,Color(color,.65*a))
    _rect(x+7,157,5,43,Color(color,a),2)
    _txt(g.impact.title,x+24,178,21 if g.impact.title.length()>2 else 25,Color(WHITE,a),bold)
    var size_px:=39+roundi(8.*(1.-smoothstep(.0,.136,t)))
    _txt("%d"%roundi(g.impact.last_speed),x+185,178,size_px,Color(color,a),digits,2)
    _txt("km/h",x+194,183,19,Color(color,a),bold)
    _rect(x+7,207,251.*clampf(g.impact.last_speed/118.,.05,1.),3,Color(color,.82*a),1)
    _rect(x,212,265,39,Color(.016,.07,.154,.9*a),6)
    _txt("拦网触球  %.2f m"%g.impact.block_height,x+132,231,21,Color(CYAN,a),bold,1)

func _speed_lines()->void:
    if g.third_person or g.preferences.motion<=0.:return
    var t:float=g.impact.age(g)
    if t<.0 or t>.165:return
    var block:bool=g.impact.blocking_hit
    var strength:=smoothstep(43.,83. if block else 111.,g.impact.last_speed)*(1.-smoothstep(.018,.165,t))
    strength*=g.preferences.motion
    if strength<.02:return
    # Keep all lines at the periphery. They start beyond the visible
    # viewport so a wider aspect ratio has no hard edge or letterbox.
    var half:=size*(.5/unit)
    var center:=Vector2(800,446)
    var color:=CYAN if block else Color("ffd269")
    for k in 28:
        var a:=TAU*k/28.+.098*sin(k*3.7)
        var dir:=Vector2(cos(a),sin(a))
        var r:=minf(half.x/maxf(.001,absf(dir.x)),half.y/maxf(.001,absf(dir.y)))
        var line:=.135+.205*fposmod(.618*k+.233,1.)
        var tip:=center+dir*(r*(1.-line*(1.-t*4.9)))
        var end:=center+dir*(r+12.)
        var w:=dir.orthogonal()*(2.+fposmod(4.36*k,6.))
        draw_polygon(PackedVector2Array([tip,end-w,end+w]),PackedColorArray([
            Color(color,.0),Color(color,.12*strength),Color(WHITE,.44*strength)]))

func _stamina_meter(value:float,x:float,y:float,width:float,compact:bool=false)->void:
    var level:=clampf(value,.0,100.)
    var tint:=RED if level<=30. else YELLOW if level<=60. else Color("66efc1")
    var height:=8. if compact else 12.
    _rect(x,y-height*.5,width,height,Color("354f6c"),2)
    if level>.0:_rect(x,y-height*.5,maxf(1.,width*level*.01),height,tint,2)
    _txt("%d%%"%roundi(level),x+width+(49 if compact else 58),y,19 if compact else 23,tint,lobby.jersey_font,2)

func _match()->void:
    _speed_lines()
    draw_texture_rect(bottom_fade,Rect2(-origin/unit,Vector2(size.y,size.x)/unit),false,Color(1.,1.,1.,.71),true)
    _score()
    if g.view.point_cam.between_points(g):
        g.view.point_cam.lower_third(self)
        plan_hud.changes(self,g)
        return
    var play:Dictionary=call_hud.current(g)
    if play.is_empty():_radar()
    _map()
    if play.is_empty() and g.human.blocking and g.human.airborne and g.last_kind!="block" and not g.spike_meter.is_active():
        var palm:float=maxf(g.human.joints_now[2].y,g.human.joints_now[8].y)
        _backed("封网手高  %.2f m"%palm,178,172,22,CYAN)
    elif play.is_empty() and g.mode=="match" and not g.serving() and g.human.shirt_id==1 and not (g.impact.blocking_hit and g.impact.age(g)<1.25) and not g.focus and not g.spike_meter.is_active() and not g.tactics.incoming(g) and not g.tactics.flying(g):
        var game_plan:String=g.tactics.NAMES[g.tactics.selected]
        _backed(("二传  ·  %s    十字键左右" if g.pad.active else "二传  ·  %s    滚轮切换")%game_plan,190,163,19,CYAN)
    if g.phase!="dead":
        _track_ball()
        _aim()
        if not set_hud.render(self,g):
            if play.is_empty() or not g.autopilot:
                _prompt(play)
                route_hud.render(self,g,play)
        if not play.is_empty():
            call_hud.render(self,g,play)
        if g.focus and not g.spike_meter.is_active():
            _rect(45,150,270,47,Color("081d36e6"),7,YELLOW)
            _txt("扣球瞄准   × %.2f"%Engine.time_scale,180,174,20,YELLOW,bold,1)
            if g.human.jump_level>0:
                _backed("离地  %.2f m"%maxf(.0,g.human.position.y-g.human.takeoff.y),180,220,21,CYAN)
        elif g.mode=="match" and g.touch_total>0:
            _backed("连续触球  %d"%g.touch_total,800,63,20)
    elif g.mode=="set" and not g.learning:
        set_hud.result(self,g)
    elif g.impact.landed(g):
        # Leave the court clear for the first bounce and the landing mark.
        var good:bool=g.winner==0
        var accent:=CYAN if good else RED
        var name_shot:String="重扣得分" if good and g.impact.measured_landing(g) and g.impact.power_hit and not g.last_was_net else g.outcome
        if g.impact.pinned(g):
            name_shot="钉地板"
            accent=YELLOW
        elif g.last_kind=="block":
            name_shot="拦网得分" if good else ("拦球出界" if g.outcome=="出界" else "拦球回落")
        var flight:float=g.clock-g.phase_time-g.last_touch_time
        var top:=44.-14.*(1.-smoothstep(.0,.133,g.phase_time))
        _rect(492,top,616,82,Color("041832eb"),10,Color(accent,.56))
        _rect(492,top+12,5,58,accent,2)
        _txt(name_shot,591,top+40,31,accent,bold,1)
        _line(Vector2(688,top+19),Vector2(688,top+63),Color("50677d"),1.5)
        _txt("%.2f 秒落地"%maxf(.0,flight),808,top+28,25,WHITE,bold,1)
        _txt("距网 %.2f m"%absf(g.last_floor.z),808,top+57,18,MUTED,bold,1)
        _txt("%s  回放"%_key("replay"),1016,top+40,21,MUTED,bold,1)
    else:
        var home:bool=g.winner==0 if g.mode=="match" else g.success_this_point
        var title:String=("农林得分" if home else g.tour.opponent(g.court_stage())+"得分") if g.mode=="match" else ("练习成功" if g.success_this_point else "再试一次")
        lobby.panel(540,315,520,187,Color("041832ef"),36,Color("7d9ab9"))
        lobby.panel(576,315,484,5,CYAN if home else RED,2)
        _txt(title,800,371,43,CYAN if home else RED,lobby.headline,1)
        var detail:String=g.point_label()
        if not g.success_this_point and g.mode in ["receive","dive","rush","set"]:
            var dist:float=Vector2(g.cpu.stance.x-g.human.position.x,g.cpu.stance.z-g.human.position.z).length()
            if not g.assist.enabled:
                match g.mode:
                    "receive":detail="球到腰前点左键垫球"
                    "set":detail="等球到额前，点右键托球"
                    "dive":detail="低球要提前按 %s 鱼跃"%_key("dive")
                    "rush":detail="左键垫球，低球按 %s 鱼跃"%_key("dive")
            elif g.last_kind=="body":detail="球碰到了身体，提前按左键伸臂"
            elif dist>1.7:detail="站位偏远，按方向键追蓝圈"
            else:detail="对方出手前就可以按住左键"
        if g.mode=="block" and not g.success_this_point:
            detail="二传出手就按 %s，先跟步再起跳"%_key("block") if g.assist.enabled else "横移到蓝圈，起跳时双肩正对球网"
            if g.assist.normal:detail="松开方向键跟步，看准时机按 %s 拦网"%_key("block")
        if g.mode=="spike" and not g.practiced and not g.success_this_point:
            if g.approaches==g.approaches_before:
                detail="看见蓝圈就点一下左键" if g.assist.enabled else "先跑向蓝圈，再按空格起跳"
                if g.assist.normal:detail="自动跟跑后，记得按空格起跳、左键扣球"
            elif g.last_miss!="":detail=g.last_miss
            elif g.cpu.stance.distance_to(Vector3(g.human.takeoff.x,0,g.human.takeoff.z))>.63:detail="松开方向键，跟跑到蓝圈" if g.assist.enabled or g.assist.normal else "起跳位置偏了，跟着蓝圈助跑"
            else:detail="在球落到手边之前挥臂"
        _txt(_hint(detail),800,431,23,WHITE,bold,1)
        _txt("按 %s 看回放"%_key("replay"),800,475,18,MUTED,text_font,1)
    if g.mode=="match" and not g.learning:
        var energy:float=g.stamina.value(g.human.member_id)
        lobby.panel(61,732,279,41,Color("061c35f5"),8)
        _txt("体力低" if energy<=30. else "体力",104,752,20,RED if energy<=30. else WHITE,bold,1)
        _stamina_meter(energy,146,752,119)
    lobby.panel(45,777,287,82,Color("061c35ef"),16)
    lobby.panel(45,777,94,82,Color("114ea7"),16)
    _txt("%02d"%g.jersey,90,815,46,WHITE,lobby.italic,1)
    _txt(g.Roster.player_name(g.human.member_id),153,800,21,WHITE,bold)
    lobby._value("LV.%02d"%g.growth.player_level(g.jersey),302,800,82,19,YELLOW,digits,2)
    _txt(g.Roster.job(g.human.member_id),153,835,19,CYAN,bold)
    _txt(("%d 号位 · "%g.human.zone)+("前排" if g.human.zone in [2,3,4] else "后排"),317,835,17,MUTED,text_font,2)
    var help_s:String="%s  %s 切换   Shift 冲刺   "%[g.assist.label(),"↑" if g.pad.active else "H"]
    if g.assist.enabled:help_s+="左键 接球 / 空中松手选打法"
    else:help_s+="空格 起跳   左键 垫球 / 扣球"
    help_s+="   右键 二传 / 轻吊   %s 重扣   %s 鱼跃   %s 拦网"%[_key("power"),_key("dive"),_key("block")]
    if g.mode=="set" or g.mode=="match" and not g.serving() and (g.human.shirt_id==1 or g.tactics.incoming(g)):
        help_s=("%s   ↑ 切换   十字键左右选线   B 二传   A 接球" if g.pad.active else "%s   H 切换   数字 / 滚轮选线   右键 二传   左键 接球   T 说明")%g.assist.label()
    else:help_s=_hint(help_s)
    if g.action_tip:_backed(help_s,829,854,18,Color("dbefff"))
    if g.control.enabled(g) and (g.action_tip or g.preferences.guide>0) and not g.paused_play and not g.focus:
        focus_panel.hint(self,g)
    if g.preferences.guide>0:
        _backed("%s  视角    %s  暂停"%[_key("view"),"Start" if g.pad.active else "Esc"],1446,854,18,WHITE)
        if not g.action_tip and g.phase=="ready" and not g.focus:
            _backed(g.assist.label()+("    ↑  切换" if g.pad.active else "    H  切换     Tab  按键"),800,852,18,Color("dbefff"))

func _replay()->void:
    _rect(47,47,272,59,Color("051a35ea"))
    draw_circle(Vector2(80,76),8.,YELLOW if g.replay_paused else RED)
    _txt("精彩第 %d 球"%g.report.best_index if g.report.playing else "上一球回放",109,76,23,WHITE,bold)
    if g.replay_close:
        _rect(329,47,302,59,Color("051a35ea"))
        _txt(g.replay_label,349,76,23,YELLOW,bold)
        _txt("× %.2f"%g.replay_speed,607,76,23,WHITE,digits,2)
    var bar:=1472.*clampf(g.replay_time/maxf(.001,g.replay_duration),0.,1.)
    var hold:="继续" if g.replay_paused else "暂停"
    var lens:String=["自动导播","底线全景","边线机位"][g.replay_lens]
    _rect(44,741,1512,122,Color("03142bdd"),12)
    _txt("%05.2f    /    %05.2f s"%[g.replay_time,g.replay_duration],78,780,26,WHITE,digits)
    var hint:="十字键左右  逐帧" if g.pad.active else "← →  逐帧"
    if g.phase=="end" and not g.pad.active:hint+="      拖动进度条定位"
    _txt(hint,370,780,20,MUTED,bold)
    _button("r_hold",("A  " if g.pad.active else "Space  ")+hold,849,756,199,49,g.replay_paused,false,21)
    _button("r_lens",("X  " if g.pad.active else "Tab  ")+lens,1060,756,233,49,false,false,21)
    _button("r_end",_key("replay")+"  结束回放",1305,756,225,49,false,false,21)
    _rect(64,829,1472,6,Color("4c677c"))
    if bar>1.:_rect(64,829,bar,6,YELLOW)
    if is_finite(g.replay_impact) and g.replay_impact>=0.:
        var x:float=64.+1472.*g.replay_impact/maxf(.001,g.replay_duration)
        _rect(x-1.,821,3,22,CYAN)
    draw_circle(Vector2(64.+bar,832.),9.,YELLOW,true,-1,true)

func _result()->void:
    if g.mode=="match":
        g.report.draw(self)
        return
    if g.mode=="spike" and not g.learning:
        g.attack_report.draw(self,g)
        return
    draw_rect(Rect2(-origin/unit,size/unit),Color("030f24c9"))
    lobby.panel(355,65,890,765,Color("071626f9"),55,Color("527eac"))
    lobby.panel(410,65,835,6,YELLOW,2)
    _txt("练习结算",796,143,58,WHITE,lobby.headline,1)
    _txt(NAMES[g.current_mode],800,226,29,CYAN,bold,1)
    var metric:="拦到" if g.mode=="block" else ("配合成功" if g.mode=="set" else "成功")
    _txt("%s %d / %d 球"%[metric,g.successes,g.attempts],800,296,49,WHITE,lobby.headline,1)
    var who:String=g.human.title()
    _txt(who,800,369,26,WHITE,bold,1)
    if g.mode=="set":
        var b=g.tactics
        _txt("二传 %d 次      配合成功 %d 次      直接得分 %d 次"%[b.deliveries,b.connections,b.points],800,408,22,WHITE,bold,1)
        if g.mode=="set":
            var recap:PackedStringArray=[]
            for i in [1,2,3,4,5,0]:
                if b.routes_used.has(i):recap.append("%s ×%d"%[b.NAMES[i],b.routes_used[i]])
            _txt("    ".join(recap) if recap.size()>0 else "按一次右键，跟着蓝圈跑到球下方",800,447,20,CYAN,bold,1)
    else:_txt("起跳 %d 次      空中击球 %d 次      挥空 %d 次"%[g.approaches,g.airborne_hits,g.missed_swings],800,408,20,MUTED,bold,1)
    if g.mode in ["block","spike"]:
        var pace:="最快扣球 %d km/h"%roundi(g.top_spike) if g.top_spike>0. else "拦网触球 %d 次"%g.block_touches
        var record:float=maxf(g.top_contact,g.tactics.best_height)
        if record>3.3:pace+="     最高击球 %.2f 米"%record
        _txt("%s      钉地板 %d 球      拦网得分 %d 球"%[pace,g.floor_pins,g.block_points],800,447,22,CYAN,bold,1)
    var recipient:int=g.reward_jersey()
    var left:int=g.growth.available(recipient)
    var reward:="%02d 号 %s    训练点 +%d"%[recipient,g.Roster.player_name(g.Roster.home_id(recipient)),g.reward_points]
    if g.reward_points==0:
        reward="至少成功 1 球可获训练点"
    if g.reward_tickets>0:reward+="    招募券 +%d"%g.reward_tickets
    if g.growth_write_failed:reward="存档写入失败"
    lobby.panel(477,482,646,73,Color("113564"),15)
    lobby.icon(9,527,518,31,YELLOW)
    lobby._value(reward,550,518,376,22,YELLOW,bold,0)
    lobby._value("训练点  %d"%left,1076,518,138,22,CYAN,bold,2)
    _button("start","再来一局",476,591,316,73,false,true,27)
    _button("upgrade","球员升级",809,591,316,73,true,false,27)
    _button("back","返回大厅",476,680,316,60)
    _button("replay","上一球回放",809,680,316,60)
    _txt("本机战绩    %d 场比赛    %d 场胜利"%[g.matches,g.wins],800,784,21,MUTED,text_font,1)
