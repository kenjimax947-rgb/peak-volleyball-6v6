extends RefCounted
## Try-on is a preview material. Only the confirmation writes ownership-aware
## choices. Leaving this view always restores the player's saved match kit.
const Roster=preload("res://roster.gd")
const COLORS=[Color("e4efff"),Color("69e3ff"),Color("d2a5ff"),Color("ffcf73")]
const INK=Color("061326")
const MUTED=Color("b8cfe8")
const TIMELINE=Rect2(526,682,541,56)
const STYLE_CODES=["kit0","kit3","kit4","kit5"]
var fullscreen:=false
var demo:=0
var frozen:=false
var scrubbing:=false
var note:=""
var origin_page:=""
var previous:={}
var wash:GradientTexture1D

func set_material(p,style:int)->void:
    if not is_instance_valid(p.model.player_mesh):return
    p.model.uniform.set_shader_parameter("kit_style",style)
    p.model.uniform.set_shader_parameter("libero_kit",p.shirt_id==12)

func dress(g,p)->void:
    var allowed:bool=p.team==0 and not g.online_active and not g.learning and not g.autopilot
    set_material(p,g.scout.wearing(p.number()) if allowed else 0)

func enter(g,shirt:int=-1,stars:int=-1,from_market:bool=false)->void:
    if g.phase!="menu" or g.online_active or g.pause_panel!="" or fullscreen:return
    if shirt==-1:shirt=g.jersey
    if shirt not in Roster.HOME:return
    origin_page=g.market.page if from_market else ""
    previous={"upgrade":g.upgrading,"model":g.model_view,"action":g.preview_action,"focus":g.portrait_focus,
            "jersey":g.jersey,"preview":g.preview_jersey}
    if from_market:g.market._go(g,"")
    fullscreen=true
    g.preview_drag=false
    g.upgrading=false
    g.model_view=true
    g.portrait_focus=0
    g.preview_action=previous.action and not from_market
    # Trying a card must not change the next match's captain, even on exit.
    g.preview_jersey=(previous.preview if previous.preview>=0 else previous.jersey) if from_market else -1
    switch(g,shirt)
    if stars in g.scout.KITS:try_on(g,stars)
    _refresh(g)

func switch(g,n:int)->void:
    if n not in Roster.HOME:return
    g.choose_shirt(n)
    demo=g.scout.wearing(n)
    set_material(g.human,demo)
    note=""
    scrub_stop(g)
    frozen=false

func try_on(g,selected:int)->void:
    if selected not in g.scout.KITS:return
    demo=selected
    note=""
    set_material(g.human,demo)

func commit(g)->bool:
    var n:int=g.jersey
    var old:int=g.scout.wearing(n)
    if old==demo:return true
    if not g.scout.wear(n,demo):return false
    if not g.test_run and not g._save_training():
        g.scout.wear(n,old)
        g.growth_write_failed=true
        try_on(g,old)
        note="存档已更新，请重开游戏" if g.writer.conflicts.has(g.training_path) else "未保存，已恢复原球衣"
        return false
    g.growth_write_failed=false
    g.growth_unsaved=false
    note="已保存，单机比赛与训练生效"
    return true

func _refresh(g)->void:
    g.screen.selected=""
    g.screen.hitboxes.clear()
    g.screen.queue_redraw()

func leave(g,return_to_page:bool=true)->void:
    scrub_stop(g)
    var back:=origin_page
    origin_page=""
    fullscreen=false
    frozen=false
    g.preview_action=previous.get("action",false)
    g.upgrading=previous.get("upgrade",false)
    g.model_view=previous.get("model",true)
    g.portrait_focus=previous.get("focus",0)
    g.stage_time=.0
    g.portrait_yaw=.0
    if back!="":
        if return_to_page:
            g.choose_shirt(previous.jersey)
            g.preview_jersey=previous.preview
        else:g.preview_jersey=-1
    set_material(g.human,g.scout.wearing(g.jersey))
    if return_to_page and back!="":
        g.market._go(g,back)
        g.market.clock=1.35
    g._save()
    _refresh(g)

func scrub_stop(g)->void:
    g.preview_drag=false
    scrubbing=false

func scrub(g,mouse:Vector2)->void:
    if not fullscreen or not g.preview_action:return
    var point:Vector2=(mouse-g.screen.origin)/g.screen.unit
    var x:=clampf((point.x-TIMELINE.position.x-12.)/(TIMELINE.size.x-24.),0.,.9999)
    g.stage_time=(float(g.preview_index())+x)*g.CLIP_TIME
    scrubbing=true
    frozen=true

func _clip(g,i:int,at:float=.0)->void:
    g.preview_action=true
    frozen=false
    g.stage_time=posmod(i,g.SPIKE_CLIPS.size())*g.CLIP_TIME+at
    g.portrait_yaw=.0

func act(g,code:String)->void:
    if code=="":return
    if code=="next_model":
        step(g,1)
        return
    if code=="locker_back":leave(g)
    elif code.begins_with("shirt"):switch(g,int(code.trim_prefix("shirt")))
    elif code in STYLE_CODES:try_on(g,int(code.right(1)))
    elif code=="wear":commit(g)
    elif code=="get_card":
        var target:int=g.jersey
        if origin_page!="":
            g.choose_shirt(previous.jersey)
            g.preview_jersey=previous.preview
        leave(g,false)
        g.menu_action("scout")
        if target in g.scout.BANNERS:g.scout.select_feature(target)
        return
    elif code=="locker_train":
        leave(g,false)
        g.preview_action=false
        g.menu_action("upgrade")
        return
    elif code=="motion_demo":
        if not g.preview_action:_clip(g,0)
    elif code.begins_with("pose_"):
        g.portrait_focus=clampi(code.get_slice("_",1).to_int(),-2,1)
        g.preview_action=false
        g.portrait_yaw=.0
        frozen=false
    elif code=="freeze" and g.preview_action:frozen=not frozen
    elif code=="contact" and g.preview_action:
        g.stage_time=g.preview_index()*g.CLIP_TIME+1.56
        frozen=true
    elif code=="next_clip":_clip(g,g.preview_index()+1)
    elif code=="reset_angle":g.portrait_yaw=.0
    elif code.begins_with("clip_") and g.jersey==9:_clip(g,int(code.right(1)))
    else:return
    g.audio.play_cue("click")
    g.screen.queue_redraw()

func step(g,direction:int)->void:
    act(g,"shirt"+str(g.LINEUP_ORDER[posmod(g.LINEUP_ORDER.find(g.jersey)+direction,g.LINEUP_ORDER.size())]))

func key_press(g,key:Key)->void:
    if key in [KEY_ESCAPE,KEY_K]:act(g,"locker_back")
    elif key in [KEY_LEFT,KEY_A]:step(g,-1)
    elif key in [KEY_RIGHT,KEY_D]:step(g,1)
    elif key==KEY_TAB:act(g,"pose_0" if g.preview_action else "motion_demo")
    elif key==KEY_SPACE:act(g,"freeze" if g.preview_action else "motion_demo")
    elif key==KEY_ENTER:act(g,"wear" if demo==0 or g.scout.copies(g.jersey,demo)>0 else "get_card")
    elif key==KEY_C:act(g,"contact")
    elif key==KEY_R:act(g,"reset_angle")
    elif key>=KEY_1 and key<=KEY_4:act(g,STYLE_CODES[key-KEY_1])
    elif key in [KEY_UP,KEY_DOWN]:
        var next:=posmod(g.scout.KITS.find(demo)+(1 if key==KEY_DOWN else -1),4)
        act(g,STYLE_CODES[next])

func pad(g,button:int)->void:
    match button:
        JOY_BUTTON_B:act(g,"locker_back")
        JOY_BUTTON_X:act(g,"pose_0" if g.preview_action else "motion_demo")
        JOY_BUTTON_Y:act(g,"freeze" if g.preview_action else "motion_demo")
        JOY_BUTTON_LEFT_SHOULDER:step(g,-1)
        JOY_BUTTON_RIGHT_SHOULDER:step(g,1)

func _jersey(o,at:Vector2,idx:int,n:int)->void:
    var tint:Color=([Color("eaf4ff"),Color("84deeb"),Color("d7baff"),Color("ffa339")] if n==18 else [Color("2464d2"),Color("1086b4"),Color("694fc0"),Color("152c5c")])[idx]
    var contour:=PackedVector2Array([Vector2(-9,-25),Vector2(-26,-19),Vector2(-33,-5),Vector2(-22,2),Vector2(-19,-4),Vector2(-19,25),Vector2(19,25),Vector2(19,-4),Vector2(22,2),Vector2(33,-5),Vector2(26,-19),Vector2(9,-25),Vector2(0,-17),Vector2(-9,-25)])
    for j in contour.size():contour[j]+=at
    o.draw_colored_polygon(contour,tint)
    o.draw_polyline(contour,COLORS[idx],1.5,true)
    for i in [-1,1]:
        o._line(at+Vector2(8*i,-22),at+Vector2(25*i,-16),COLORS[idx],2.)
    o._txt(str(n),at.x,at.y+3,22,INK if n==18 else COLORS[idx],o.lobby.jersey_font,1)

func _kits(o)->void:
    var g=o.g
    var l=o.lobby
    var n:int=g.jersey
    var st=g.scout
    var worn:int=st.wearing(n)
    var count:=0
    for level in [3,4,5]:
        if st.copies(n,level)>0:count+=1
    o._txt("专属球衣",1202,170,30,o.WHITE,l.headline)
    o._txt("%d / 3"%count,1515,170,23,l.SKY,o.digits,2)
    for i in 4:
        var y:=207.+i*90
        var k:int=st.KITS[i]
        var selected:bool=k==demo
        var unlocked:bool=k==0 or st.copies(n,k)>0
        var accent:Color=COLORS[i]
        var over:bool=l._action(STYLE_CODES[i],Rect2(1196,y,327,79))
        o._rect(1196,y,327,79,Color("1c3b5af9") if selected else Color("122e46f0") if over else Color("081928e3"),9,accent if selected or over else l.HAIR,2 if selected else 1)
        _jersey(o,Vector2(1246,y+39),i,n)
        var name:String=st.kit_name(n,k)
        o._txt(name,1296,y+25,22,accent,o.bold)
        if k:g.market._stars(o,1334,y+55,k,7.,accent)
        else:o._txt("基础款",1296,y+55,17,MUTED,o.bold)
        o._txt("已穿戴" if k==worn else "可穿戴" if unlocked else "试穿",1503,y+39,18,l.LIME if k==worn else MUTED,o.bold,2)
    var owned:bool=demo==0 or st.copies(n,demo)>0
    var prompt:="已穿戴" if worn==demo else "穿上球衣" if owned else "前往招募"
    var hot:=false
    if demo!=worn:hot=l._action("wear" if owned else "get_card",Rect2(1196,581,327,61))
    o._rect(1196,581,327,61,Color("16334b") if demo==worn else o.WHITE if hot else l.LIME,9)
    o._txt(prompt,1359,611,24,MUTED if demo==worn else INK,o.bold,1)
    var line:="外观不影响球员能力" if owned else "获得该球员的 %d 星卡可穿戴"%demo
    l._value(note if note!="" else line,1359,672,352,19,MUTED if note=="" else l.SKY,o.bold)

func _timeline(o)->void:
    var g=o.g
    var l=o.lobby
    var progress:float=fposmod(g.stage_time,g.CLIP_TIME)/g.CLIP_TIME
    var start:=TIMELINE.position.x+12.
    var width:=TIMELINE.size.x-24.
    var cursor:float=start+progress*width
    var hit:float=start+1.56/g.CLIP_TIME*width
    l._segment("freeze","播放" if frozen else "暂停",408,688,107,false)
    l._segment("contact","触球帧",1083,688,119,false)
    o._rect(start,707,width,6,Color("48627f"),3)
    if cursor>start+1.:o._rect(start,707,cursor-start,6,l.SKY,3)
    o._rect(hit-2,700,4,20,l.LIME,2)
    o.draw_circle(Vector2(cursor,710),8.,o.WHITE,true,-1,true)

func render(o)->void:
    var g=o.g
    var l=o.lobby
    var n:int=g.jersey
    var id:=Roster.home_id(n)
    var outside:Vector2=o.origin/o.unit
    if not wash:wash=o._gradient([0.,.19,.34,.49,.66,.8,1.],[Color("031124fb"),Color("06162ab8"),Color("06162916"),Color("03111b00"),Color("0616290a"),Color("06162aa2"),Color("031124fa")])
    o.draw_texture_rect(wash,Rect2(-outside,Vector2(1600.,900.)+2.*outside),false)
    o._rect(-outside.x,-outside.y,1600+2*outside.x,98+outside.y,Color("031125de"),0)
    l._rule(-outside.x,98,1600+outside.x*2,l.HAIR)
    var home:bool=l._action("locker_back",Rect2(47,21,189,56))
    l.icon(12,79,49,32,l.LIME if home else o.WHITE)
    o._txt("返回" if origin_page=="" else "返回招募",110,48,23,o.WHITE,o.bold)
    var choices:=["pose_-2","pose_-1","pose_0","pose_1","motion_demo"]
    for i in 5:
        var on:bool=g.preview_action if i==4 else not g.preview_action and g.portrait_focus==i-2
        l._segment(choices[i],["装备","全身","半身","面部","动作"][i],439.+146*i,27,132,on)
    l._segment("reset_angle","复位视角",1331,27,182,false)
    o._txt("农林   /   %s  ·  %d cm"%[Roster.job(id),Roster.height_cm(id)],81,174,24,l.SKY,o.bold)
    o._txt("%02d"%n,69,286,182,o.WHITE,l.italic)
    o._txt(Roster.player_name(id),80,413,57,o.WHITE,l.headline)
    o._txt("LV.%02d"%g.growth.player_level(n),85,482,34,l.LIME,l.italic)
    l._segment("locker_train","球员成长   ›",82,530,206,false)
    if g.preview_action:
        var move:String={0:"跳发球",1:"二传托球",2:"双手拦网",3:"跳起扣球",4:"单手轻吊",5:"双手拦网",12:"鱼跃救球"}.get(g.human.shirt_id,"动作展示")
        if n==9:
            move=g.SPIKE_LABELS[g.preview_index()]
            l._segment("next_clip","下一动作   ›",80,679,206,false)
        o._txt(move,83,628,25,o.WHITE,o.bold)
        _timeline(o)
    else:
        o._backed("LB / RB  换人    右摇杆  旋转    X  动作" if g.pad.active else "拖动旋转     滚轮缩放     ← →  换人     Tab  动作预览",800,708,21,o.WHITE)
    _kits(o)
    l._lineup()
