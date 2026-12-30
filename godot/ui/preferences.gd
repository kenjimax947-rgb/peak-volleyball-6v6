extends RefCounted
## Only presentation choices live here. The simulation, target angles,
## time scale and contact solver never use a camera or HUD preference.
const OPTIONS={
    "camera":["开场视角","自动选择","第一人称","全场视角"],
    "motion":["镜头震动","动感","柔和","稳定"],
    "guide":["比赛提示","精简","标准","教学"],
    "assist_line":["瞄准辅助","无标记","落点","落点与轨迹"]
}
const DEFAULTS={"camera":0,"motion":1,"guide":1,"assist_line":2}
var values:=DEFAULTS.duplicate()
var high_visibility:=true
var score_shots:=true
var motion:float:
    get:return [1.,.35,.0][values.motion]
var guide:int:
    get:return values.guide
var markers:int:
    get:return values.assist_line

func restore(c:ConfigFile)->void:
    for key in DEFAULTS:
        var value=c.get_value("display",key,DEFAULTS[key])
        values[key]=value if typeof(value)==TYPE_INT and value>=0 and value<3 else DEFAULTS[key]
    var enabled=c.get_value("display","high_visibility",true)
    high_visibility=enabled if typeof(enabled)==TYPE_BOOL else true
    var shots=c.get_value("display","score_shots",true)
    score_shots=shots if typeof(shots)==TYPE_BOOL else true

func save_into(c:ConfigFile)->void:
    for key in DEFAULTS:c.set_value("display",key,values[key])
    c.set_value("display","high_visibility",high_visibility)
    c.set_value("display","score_shots",score_shots)

func cutaway()->bool:
    return score_shots and motion>.0

func wide(mode:int)->bool:
    return values.camera==2 or (values.camera==0 and mode==3)

func toggle_lens(g)->void:
    g.third_person=not g.third_person
    # Persist an explicit in-game camera choice. Lessons use their own lens.
    if not g.learning and not g.online_active:
        values.camera=2 if g.third_person else 1
        g._save()
    g.view.reset(g)

func apply(g,code:String)->bool:
    if code=="score_shots":
        score_shots=not score_shots
        return true
    if code=="high_visibility":
        high_visibility=not high_visibility
        return true
    var k:=code.left(-1)
    if not OPTIONS.has(k) or code.right(1) not in ["0","1","2"]:return false
    values[k]=code.right(1).to_int()
    if k=="camera" and g.paused_play and not g.learning:
        g.third_person=wide(g.current_mode)
        g.view.reset(g)
    if k=="guide":g.action_tip=guide==2
    return true

func _row(o,key:String,captions:Array,row:int,chosen:int)->void:
    var y:=210.+row*67
    o._txt(captions[0],329,y+22,23,o.WHITE,o.bold)
    for j in 3:
        var code:String=key+str([5,11,25][j] if key=="length" else j)
        o.lobby._segment(code,captions[j+1],571.+238*j,y,224,j==chosen)

func draw(o)->void:
    var g=o.g
    var l=o.lobby
    o._rect(267,64,1066,776,Color("06172bfE"),13,Color("365578"))
    o._rect(305,64,154,5,l.LIME,2)
    l.icon(2,345,135,36,l.SKY)
    o._txt("比赛设置",382,132,39,o.WHITE,l.headline)
    o._button("gamepad","手柄设置",752,106,164,52)
    o._button("bindings","键盘改键",932,106,166,52)
    o._button("dismiss","完成",1114,106,159,52,false,true)
    l._rule(327,182,946)
    _row(o,"length",["赛制","5 分","11 分","25 分"],0,[5,11,25].find(g.match_length))
    _row(o,"sens",["鼠标灵敏度","低","中","高"],1,0 if g.aim_sensitivity<.84 else 2 if g.aim_sensitivity>1.16 else 1)
    _row(o,"slow",["扣球慢动作","更慢","标准","更快"],2,g.FOCUS_RATES.find(g.motion_rate))
    var i:=3
    for key in OPTIONS:
        _row(o,key,OPTIONS[key],i,values[key])
        i+=1
    l._rule(327,683,946)
    o._button("sound","比赛音效 "+("开" if g.sound_on else "关"),327,707,177,50,g.sound_on,false,20)
    o._button("look","自动跟球 "+("开" if g.follow_ball else "关"),518,707,178,50,g.follow_ball,false,20)
    o._button("high_visibility","排球高亮 "+("开" if high_visibility else "关"),710,707,178,50,high_visibility,false,20)
    o._button("score_shots","得分特写 "+("开" if score_shots else "关"),902,707,178,50,cutaway(),false,20)
    o._button("fullscreen","切换全屏",1094,707,179,50,false,false,20)
    var note:="赛制下一场生效，其他选项即时保存。自动视角仅在二传练习时切换到全场。"
    if o.selected.begins_with("motion"):note="稳定模式关闭震动、速度线和得分特写，减弱招募动画。"
    elif o.selected=="score_shots":note="镜头稳定时暂停使用得分特写。" if motion==.0 else "单机比赛得分后，短暂展示场上球员。关闭后保留比赛镜头。"
    elif o.selected.begins_with("guide"):note="精简只显示动作，标准增加当下提示，教学保留常用按键。"
    elif o.selected.begins_with("assist_line"):note="轨迹按当前腕部角度估算，十字表示预计触网或出界。"
    elif g.profile_unsaved:note="本次设置未能保存，请检查本机存储空间。"
    o._txt(note,329,793,19,o.MUTED,o.text_font)
