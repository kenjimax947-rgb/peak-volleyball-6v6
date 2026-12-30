extends RefCounted
## All draw state lives in Scout. This view only holds the current receipt.
const Roster=preload("res://roster.gd")
const ACE=preload("res://assets/star/champion.png")
const SETTER=preload("res://assets/star/setter.png")
const LIBERO=preload("res://assets/star/libero.png")
const KEYS=[ACE,SETTER,LIBERO]
const THEMES=[Color("ffce67"),Color("83e6ff"),Color("ffa96c")]
const ROLES=["主攻","二传","自由人"]
const WHITE=Color("fffdf7")
const AMBER=Color("ffce67")
const MUTED=Color("c7d3e3")
const NIGHT=Color("071423")
const LINE=Color("becbe844")
const TONES=[Color("7bcfff"),Color("cd9bff"),Color("ffce67")]
const TITLES=["新秀","精英","王牌"]
var page:=""
var receipt:Array=[]
var inspect_index:=0
var clock:=0.
var best:=3
var warning:=""
var sheet:=0
var tier:=3
var stage=preload("res://ui/recruit_stage.gd").new()
var ball_view:SubViewport
var ball:Node3D
var highlight:Dictionary
var shade:GradientTexture1D
var fade:GradientTexture1D

func _go(g,next:String)->void:
    if page=="result" or (page=="reveal" and next!="result"):g.audio.stop_crowd()
    if page in ["reveal","card"]:
        stage.hide()
        if is_instance_valid(ball_view):ball_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
    page=next
    clock=0.
    warning=""
    sheet=0
    if next=="card" and not receipt.is_empty():
        var entry:Dictionary=receipt[inspect_index]
        stage.show_kit(g,entry.shirt,entry.stars)
    g.preview_drag=false
    g.screen.hitboxes.clear()
    g.screen.selected=""
    g.screen.queue_redraw()

func step(g,by:int)->void:
    var n:int=g.scout.BANNERS.find(g.scout.featured)
    act(g,"event"+str(posmod(n+by,3)))

func act(g,code:String)->void:
    if code=="":return
    if page=="":
        if code=="scout":_go(g,"banner")
        else:return
    elif page=="result" and code=="show_cards":
        inspect_index=0
        _go(g,"card")
    elif page=="card":
        var entry:Dictionary=receipt[inspect_index]
        if code in ["card_prev","card_next"]:
            inspect_index=posmod(inspect_index+(-1 if code=="card_prev" else 1),receipt.size())
            _go(g,"card")
        elif code.begins_with("show_") and code.trim_prefix("show_").is_valid_int():
            var idx:=int(code.trim_prefix("show_"))
            if idx>=0 and idx<receipt.size() and idx!=inspect_index:
                inspect_index=idx
                _go(g,"card")
        elif code=="card_fit":g.gallery.enter(g,entry.shirt,entry.stars,true)
        elif code in ["card_upgrade","card_play"]:
            _go(g,"")
            g.preview_action=false
            g.menu_action("shirt"+str(entry.shirt))
            if code=="card_upgrade":g.menu_action("upgrade")
            else:
                g.upgrading=false
                g.menu_action("mode0")
        elif code=="scout_back":
            _go(g,"result")
            clock=1.35
        else:return
    elif code=="scout_back" or code=="continue":
        if page=="reveal":_finish(g)
        elif page=="banner":_go(g,"")
        else:_go(g,"banner")
    elif page=="reveal":
        if code=="skip":_finish(g)
        return
    elif page=="banner" and code in ["event0","event1","event2"]:
        var n:int=g.scout.BANNERS[int(code.right(1))]
        if n==g.scout.featured:return
        g.scout.select_feature(n)
        clock=.0
        warning=""
    elif page=="result" and code=="try_kit":
        g.gallery.enter(g,highlight.shirt,highlight.stars,true)
    elif page=="result" and code=="scout_exit":
        _go(g,"")
        g.menu_action("lobby")
    elif page=="banner" and code in ["pull1","pull10"]:
        var amount:=10 if code=="pull10" else 1
        if g.scout.tickets<amount:
            warning="招募券不足，完成比赛或专项训练可获得招募券"
            return
        receipt=g.recruit(amount)
        if receipt.is_empty():
            warning="其他窗口已更新存档，请重开游戏。本次未扣券" if g.writer.conflicts.has(g.training_path) else "保存失败，本次招募已撤销，未扣券"
            return
        best=3
        for entry in receipt:best=maxi(best,entry.stars)
        for entry in receipt:
            if entry.stars==best:
                highlight=entry
                if entry.shirt==g.scout.featured:break
        _go(g,"reveal")
        _roll(g)
        g.audio.crowd(0,false)
        g.audio.play_cue("spike",.57)
        return
    elif page=="banner" and code in ["info","album","history"]:_go(g,code)
    elif page=="history" and code in ["older","newer"]:
        sheet=clampi(sheet+(1 if code=="older" else -1),0,maxi(0,ceili(g.scout.history.size()/10.)-1))
    elif page=="album" and code in ["tier3","tier4","tier5"]:tier=int(code.right(1))
    elif page=="album" and code.begins_with("train_"):
        var n:=int(code.get_slice("_",1))
        g.gallery.enter(g,n,tier,true)
    elif page=="result" and code.begins_with("train_"):
        var n:=int(code.get_slice("_",1))
        if n not in Roster.HOME:return
        _go(g,"")
        g.preview_action=false
        g.menu_action("shirt"+str(n))
        g.menu_action("upgrade")
    else:return
    g.audio.play_cue("click")

func key_press(g,key:Key)->void:
    if key in [KEY_ESCAPE,KEY_G]:act(g,"scout_back")
    elif page=="banner":
        if key in [KEY_LEFT,KEY_RIGHT]:step(g,1 if key==KEY_RIGHT else -1)
        if key==KEY_1:act(g,"pull1")
        if key==KEY_0:act(g,"pull10")
        if key==KEY_H:act(g,"history")
        if key==KEY_C:act(g,"album")
    elif page=="card":
        if key==KEY_LEFT:act(g,"card_prev")
        elif key==KEY_RIGHT:act(g,"card_next")
        elif key in [KEY_K,KEY_ENTER]:act(g,"card_fit")
        elif key==KEY_U:act(g,"card_upgrade")
        elif key in [KEY_SPACE,KEY_V]:act(g,"scout_back")
    elif page=="result" and key==KEY_K:act(g,"try_kit")
    elif page=="result" and key==KEY_V:act(g,"show_cards")
    elif page=="history" and key in [KEY_LEFT,KEY_RIGHT]:act(g,"newer" if key==KEY_LEFT else "older")
    elif page=="album" and key in [KEY_LEFT,KEY_RIGHT]:tier=3+posmod(tier-3+(1 if key==KEY_RIGHT else -1),3)
    elif key in [KEY_SPACE,KEY_ENTER]:act(g,"scout_back")

# Reuse the Blender match ball. Its own world keeps the miniature out of
# the game camera and prevents lighting or physics changes on the court.
func _roll(g)->void:
    if not is_instance_valid(ball_view):
        ball_view=SubViewport.new()
        ball_view.size=Vector2i(512,512)
        ball_view.own_world_3d=true
        ball_view.transparent_bg=true
        ball_view.msaa_3d=Viewport.MSAA_2X
        g.screen.add_child(ball_view)
        var eye:=Camera3D.new()
        eye.projection=Camera3D.PROJECTION_ORTHOGONAL
        eye.size=.22
        eye.position.z=.6
        ball_view.add_child(eye)
        ball=preload("res://ball_art.gd").new()
        ball_view.add_child(ball)
        for i in 3:
            var light:=DirectionalLight3D.new()
            light.rotation_degrees=[Vector3(-38,-35,0),Vector3(20,47,0),Vector3(-25,146,0)][i]
            light.light_color=[Color.WHITE,Color("9dc4ff"),Color("fff2ae")][i]
            light.light_energy=[1.45,.44,2.6][i]
            ball_view.add_child(light)
    ball_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func _finish(g)->void:
    var skipped:bool=clock<1.74
    _go(g,"result")
    if skipped or best<4:
        g.audio.stop_crowd()
        g.audio.play_cue("cheer",.53 if best>=4 else .32)
        g.pad.rumble(g,.33 if best==5 else .19)
    else:g.audio.play_cue("click",.62)

func update(g,dt:float)->void:
    clock+=dt
    if page=="card":
        stage.pose(clock)
    if page=="reveal":
        if clock>=.947 and clock-dt<.947:g.audio.play_spike_meter([57.,81.,113.][best-3])
        if best>=4 and clock>=1.53 and (not is_instance_valid(stage.world) or stage.world.render_target_update_mode==SubViewport.UPDATE_DISABLED):
            stage.show_kit(g,highlight.shirt,best,true)
        if is_instance_valid(ball):ball.rotation=Vector3(clock*3.2,clock*6.,clock*1.6)
        if clock>=1.74 and best>=4:
            if is_instance_valid(ball_view):ball_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
            stage.pose(clock-1.74)
            if clock-dt<1.74:
                g.audio.crowd(0,true)
                g.pad.rumble(g,.4 if best==5 else .21)
            if clock<3.32:return
        if clock>=1.74:_finish(g)

func _star(s,pos:Vector2,r:float,tint:Color)->void:
    var points:=PackedVector2Array()
    for i in 10:
        points.append(pos+Vector2.UP.rotated(PI*i/5.)*r*(1. if i%2==0 else .49))
    s.draw_colored_polygon(points,tint)

func _stars(s,x:float,y:float,count:int,r:float,c:Color)->void:
    for i in count:_star(s,Vector2(x+(i-(count-1)*.5)*r*2.35,y),r,c)

func _ticket(s,x:float,y:float,c:Color,ink:Color)->void:
    s._rect(x-18,y-11,36,22,c,3)
    for dx in [-18,18]:s.draw_circle(Vector2(x+dx,y),3.3,ink)
    _star(s,Vector2(x,y),8,ink)

func _button(s,code:String,label:String,x:float,y:float,w:float,h:float,primary:bool=false,sz:int=23)->void:
    var over:bool=s.lobby._action(code,Rect2(x,y,w,h))
    var bg:Color=(WHITE if over else AMBER) if primary else (Color("38445a") if over else Color("111f32eb"))
    s._rect(x,y,w,h,bg,9,WHITE if over else Color.TRANSPARENT if primary else LINE)
    s._txt(label,x+w*.5,y+h*.5-1,sz,NIGHT if primary else WHITE,s.bold,1)

func _dust(s,tone:Color,number:int)->void:
    for i in number:
        var x:=fposmod(i*763.45+clock*(14+i%16),1620.)-10
        var y:=fposmod(i*429.1-clock*(19+i%61),940.)-20.
        var alpha:=.24+.21*sin(i+clock*3.)
        s.draw_circle(Vector2(x,y),1.+i%3,Color(tone,alpha),true,-1,true)

func _bar(s)->void:
    var g=s.g
    var pad:Vector2=s.origin/s.unit
    s._rect(-pad.x,-pad.y,1600+2*pad.x,96+pad.y,Color("060e18bc"),0)
    s.lobby._rule(0,95,1600,LINE)
    var over:bool=s.lobby._action("scout_back",Rect2(46,16,157,63))
    s.lobby.icon(12,76,47,32,AMBER if over else WHITE)
    s._txt(("返回成长" if g.upgrading else "返回大厅") if page=="banner" else "返回招募",109,45,22,WHITE,s.bold)
    if page=="banner":
        var st=g.scout
        var current:int=st.BANNERS.find(st.featured)
        for i in 3:
            var x:=488.+185*i
            var chosen:bool=current==i
            var hot:bool=s.lobby._action("event"+str(i),Rect2(x,9,175,78))
            var tint:Color=THEMES[i]
            if chosen:
                s._rect(x,9,175,78,Color(tint,.085),7)
                s._rect(x+25,90,125,5,tint,2)
            s._txt("%02d"%st.BANNERS[i],x+34,47,29,tint if chosen or hot else MUTED,s.lobby.italic,1)
            s._txt(ROLES[i]+"精选",x+106,45,22,tint if chosen or hot else WHITE,s.bold,1)
        s._txt("LB" if g.pad.active else "←",454,46,25,MUTED,s.bold,1)
        s._txt("RB" if g.pad.active else "→",1063,46,25,MUTED,s.bold,1)
    else:s._txt({"album":"球星图鉴","history":"招募记录","info":"招募规则"}.get(page,"球星招募"),800,45,30,WHITE,s.bold,1)
    s._rect(1304,21,235,52,Color("091423d9"),26,LINE)
    _ticket(s,1340,47,AMBER,NIGHT)
    s._txt("招募券",1370,45,21,WHITE,s.bold)
    s.lobby._value(str(g.scout.tickets),1512,46,74,28,AMBER,s.digits,2)

func _banner(s)->void:
    var st=s.g.scout
    var chosen:int=st.BANNERS.find(st.featured)
    var id:=Roster.home_id(st.featured)
    var player:=Roster.player_name(id)
    var color:Color=THEMES[chosen]
    s.draw_texture_rect(KEYS[chosen],Rect2(0,0,1600,900),false)
    s.draw_texture_rect(shade,Rect2(0,0,1600,900),false)
    s.draw_texture_rect(fade,Rect2(0,0,900,1600),false,Color.WHITE,true)
    _dust(s,color,53)
    s._rect(81,165,6,25,color,1)
    s._txt("球星招募    /    ACE  SERIES    %02d"%(chosen+1),105,176,22,color,s.bold)
    s._txt(st.NAMES[chosen],70,271,97,WHITE,s.lobby.headline)
    s._txt(player,81,380,46,WHITE,s.bold)
    var shift:=45. if player.length()>=3 else 0.
    _stars(s,288+shift,382,5,16,AMBER)
    s._rect(405+shift,360,126,42,color,6)
    s._txt("概率提升",468+shift,380,21,NIGHT,s.bold,1)
    s._txt("%02d 号    /    %s    /    %d cm"%[st.featured,Roster.job(id),Roster.height_cm(id)],84,448,24,MUTED,s.bold)
    s._txt("下一张五星必得"+player if st.featured_due else "抽到五星时，有 50% 概率获得"+player,84,508,24,color,s.bold)
    s._txt("三个主题共享保底进度",84,553,19,MUTED,s.text_font)
    for i in 2:
        var x:=82.+i*281
        var limit:int=st.LIMIT5 if i==0 else st.LIMIT4
        var pity:int=st.pity5 if i==0 else st.pity4
        var tone:Color=AMBER if i==0 else TONES[1]
        s._txt("五星保底" if i==0 else "四星及以上",x,612,22,WHITE,s.bold)
        s._txt("%d / %d"%[pity,limit],x+234,613,24,tone,s.digits,2)
        s._rect(x,644,234,6,Color("d5dff53d"),3)
        if pity:s._rect(x,644,234.*pity/limit,6,tone,3)
    s._txt("招募券不足，可通过比赛或训练获取" if st.tickets<1 else "比赛胜利 +3 券，落败 +1 券，训练达标 +1 券",82,705,20,MUTED,s.text_font)
    for i in 3:_button(s,["info","history","album"][i],["概率详情","招募记录","球星图鉴"][i],80.+i*183,773,168,70,false,22)
    for i in 2:
        var x:=873.+i*330
        var amount:=1 if i==0 else 10
        var hot:bool=s.lobby._action("pull"+str(amount),Rect2(x,751,306,94))
        var bg:Color=WHITE if hot else AMBER if i else Color("ffefd1")
        if st.tickets<amount:bg=Color("9fa4ab")
        s._rect(x,751,306,94,bg,10)
        s._txt("招募一次" if i==0 else "十连招募",x+28,796,29,NIGHT,s.bold)
        _ticket(s,x+209,798,NIGHT,bg)
        s._txt("× %d"%amount,x+242,797,23,NIGHT,s.digits)
    if warning!="":
        s._rect(832,676,675,53,NIGHT,8)
        s._txt(warning,1170,701,22,AMBER,s.bold,1)
    else:s._txt("每 10 抽至少获得一张四星或五星球员卡",1510,706,22,WHITE,s.bold,2)

func _orbit(t:float)->Vector2:
    # Momentum carries the ball across the lights before it drops into frame.
    var a:=smoothstep(-.06,.77,t)
    return Vector2(1585.-785.*a,656.-206.*a-335.*sin(PI*a))

func _light_path(s,at:Vector2,t:float,c:Color,motion:float)->void:
    # The coloured wake follows the same arc as the spinning player ball.
    for i in 5:
        var outer:=i%2==0
        var last:=at
        for j in range(1,25):
            var f:=j/24.
            var v:=maxf(-.06,t-f*.33)
            var p:=_orbit(v)
            p.y+=sin(f*PI)*(i-2.)*(19.+9.*sin(i+t*5.))
            var fade:=motion*pow(1.-f,1.51)*(1.-smoothstep(.62,.91,t))
            if p.distance_squared_to(last)>.5:
                s._line(last,p,Color(c if outer else WHITE,fade*(.24 if outer else .72)),(6. if outer else 2.)*(1.-f)+1.)
            last=p
    for i in 64:
        var f:=fposmod(i*.752+t*2.,1.)
        var v:=t-.34*f
        var p:=_orbit(v)+Vector2(38.*sin(i*3.8),f*139.*cos(i*2.78))
        var alpha:=motion*(1.-f)*(1.-smoothstep(.64,.91,t))
        s.draw_circle(p,1.+(i%4)*.78,Color(c,alpha),true,-1,true)

func _reveal(s)->void:
    if clock>=1.74:
        _spotlight(s)
        return
    var t:=clock/1.74
    var motion:float=sqrt(s.g.preferences.motion)
    var c:Color=Color("a6dfff").lerp(TONES[best-3],smoothstep(.34,.53,t))
    var center:=Vector2(800,450)
    var travel:=motion>.0
    var pos:=_orbit(t) if travel else center
    var r:float=40.+55.*(smoothstep(.04,.76,t) if travel else 1.)+pow(t,13)*246.*motion
    # Luminous court lines converge on the ball. A low-motion setting keeps
    # the stage fixed, without a flash or a fast-moving wake.
    for side in [-1.,1.]:
        var left:=Vector2(800.+side*462,571.)
        var rear:=Vector2(800.+side*751,910.)
        s._line(left,rear,Color(c,.17),2.)
        s._line(left,center+Vector2(0.,121.),Color(c,.16),2.)
        s._line(left.lerp(rear,.46),Vector2(800.,727.),Color(c,.098),2.)
        for i in 5:
            var x:float=800.+side*(595.+i*45.)
            var light:=Vector2(x,29.+i*9.)
            var beam:=Vector2(800.+side*(220.-52.*i),838.)
            s.draw_polygon(PackedVector2Array([light,beam+Vector2(-166,0),beam+Vector2(166,0)]),
                PackedColorArray([Color(c,.06),Color(c,0.),Color(c,0.)]))
    _dust(s,c,108)
    if travel:_light_path(s,pos,t,c,motion)
    for i in roundi(81*motion):
        var dir:=Vector2.RIGHT.rotated(i*2.4)
        var length:=fposmod(i*73.6+clock*775.,980.)
        s._line(center+dir*length,center+dir*(length+16.+74*t),Color(c,.046+.20*smoothstep(.37,.96,t)),1+i%3)
    for i in 34:
        s.draw_circle(pos,r*(3.32-i*.071),Color(c,.019+.041*i/34.),true,-1,true)
    for i in 4:
        var rad:=r+fposmod(i*89.+clock*370.*motion,355.)
        var a:=clock*3.*motion+i*1.4
        s.draw_arc(pos,rad,a,a+4.6,100,Color(c,.55),2.3,true)
        var sparkle:=pos+Vector2.RIGHT.rotated(a)*rad
        s.draw_circle(sparkle,5.,Color(c,.73),true,-1,true)
        s.draw_circle(sparkle,2.,WHITE,true,-1,true)
    if t>.52:
        for i in best:
            var weight:=smoothstep(.52+i*.035,.63+i*.035,t)
            var x:=800.+(i-(best-1)*.5)*57.
            if weight>.01:_star(s,Vector2(x,689.),17.*weight,c)
    s.draw_texture_rect(ball_view.get_texture(),Rect2(pos-Vector2.ONE*r,Vector2.ONE*2.*r),false)
    s.draw_rect(Rect2(0,0,1600,900),Color(c,smoothstep(.84,1.,t)*.52*s.g.preferences.motion))
    _button(s,"skip","跳过  »",1388,43,153,57)

func _spotlight(s)->void:
    var inspect_here:=page=="card"
    var entry:Dictionary=receipt[inspect_index] if inspect_here else highlight
    var grade:int=entry.stars
    var n:int=entry.shirt
    var id:=Roster.home_id(n)
    var c:Color=TONES[grade-3]
    var t:=clock if inspect_here else clock-1.74
    var motion:float=sqrt(s.g.preferences.motion)
    var enter:=1.-motion*(1.-smoothstep(.0,.38,t))
    var left:=163.-86.*(1.-enter)
    var center:=Vector2(1094,450)
    var tilt:=Vector2(213,-900)
    s.draw_rect(Rect2(0.,0.,1600.,900.),Color("041022b0"))
    # Light cones converge behind the actual Blender player.
    for i in 38:
        var angle:=i*TAU/38.+t*.14*motion
        var pts:=PackedVector2Array([center,center+Vector2.RIGHT.rotated(angle)*1220.,center+Vector2.RIGHT.rotated(angle+.027+.044*(i%2))*1220.])
        s.draw_colored_polygon(pts,Color(c,.036+.013*(i%3)))
    for i in 30:
        s.draw_circle(center,603.-i*17.,Color(c,.016),true,-1,true)
    for i in 4:
        var rad:=237.+i*72+28*enter
        var a:=t*(.31+i*.12)*motion+2.19*i
        s.draw_arc(center,rad,a,a+4.37,142,Color(c,.34),1.+float(i%2),true)
        s.draw_arc(center,rad,a+4.54,a+5.38,42,Color(c,.72),4.,true)
    s.draw_colored_polygon(PackedVector2Array([Vector2(0,0),Vector2(806,0),Vector2(593,900),Vector2(0,900)]),Color("030b18d6"))
    for i in 2:
        var start:=Vector2(593+i*12,900)
        s._line(start,start+tilt,Color(c,.82 if i==0 else .31),3. if i==0 else 1.)
    s._txt("%02d"%n,790,274,372,Color(c,.13),s.lobby.italic)
    s.draw_texture_rect(shade,Rect2(0,0,1600,900),false)
    # Show the kit in the same colours as the locker. The isolated preview
    # ends when skipped or when the collection page takes over.
    var hero:=Rect2(674.+88.*(1.-enter),0.,840.,900.)
    if is_instance_valid(stage.world):s.draw_texture_rect(stage.world.get_texture(),hero,false)
    s.draw_texture_rect(fade,Rect2(0,0,900,1600),false,Color.WHITE,true)
    _dust(s,c,87)
    s._rect(left,153,6,26,c,1)
    s._txt("球星招募     /     "+("首次收集" if entry.fresh else "重复收集"),left+22,164,23,c,s.bold)
    s._txt(Roster.player_name(id),left-8,293,109,WHITE,s.lobby.headline)
    for i in grade:
        var amount:=smoothstep(.0,.16,t-.071*i)
        if amount>.01:_star(s,Vector2(left+23+i*63,409),26*amount,c)
    s._txt("%02d 号    /    %s    /    %d cm"%[n,Roster.job(id),Roster.height_cm(id)],left,483,27,WHITE,s.bold)
    s._rect(left,556,144,144,c,6)
    s.lobby.portrait(n,Rect2(left+3,559,138,138),Color.WHITE,grade)
    var skin:String=s.g.scout.kit_name(n,grade)
    s._txt(TITLES[grade-3]+"球员卡",left+171,579,25,c,s.bold)
    s._txt(("球衣解锁  ·  " if entry.fresh else "已收集  ·  ")+skin,left+171,630,22,WHITE,s.bold)
    s._txt("训练点  +%d"%entry.points,left+171,679,22,WHITE,s.bold)
    if inspect_here:
        _button(s,"scout_back","‹    返回结果",82,35,176,53)
        if receipt.size()>1:
            _button(s,"card_prev","‹",1140,38,66,51)
            _button(s,"card_next","›",1444,38,66,51)
            s._txt("第 %02d / %02d 张"%[inspect_index+1,receipt.size()],1324,63,22,WHITE,s.bold,1)
        _button(s,"card_upgrade","球员成长",89,786,178,68,false,22)
        _button(s,"card_play","选为主控",280,786,178,68,false,22)
        _button(s,"card_fit","试穿球衣",471,786,188,68,true,22)
        if receipt.size()>1:
            for i in receipt.size():
                var x:=810.+i*68.
                var card:Dictionary=receipt[i]
                var on:=inspect_index==i
                var tint:Color=TONES[card.stars-3]
                var selected:bool=s.lobby._action("show_"+str(i),Rect2(x,776,64,87))
                var y:=778. if on or selected else 792.
                s._rect(x+1,y,61,70,tint if on else NIGHT,4,WHITE if selected else tint,2)
                s.lobby.portrait(card.shirt,Rect2(x+4,y+3,55,55),WHITE if on or selected else Color("bdcdda"),card.stars)
                if on:s._rect(x+8,y+59,47,6,WHITE,3)
        return
    if t<.29:s.draw_rect(Rect2(0,0,1600,900),Color(c,.68*s.g.preferences.motion*(1.-t/.29)))
    _button(s,"skip","跳过  »",1388,43,153,57)

func _card(s,n:int,stars:int,x:float,y:float,w:float,note:String,slot:int,fresh:bool=false,owned:bool=true)->void:
    var tone:Color=TONES[stars-3] if owned else Color("74869d")
    var h:=w*1.38
    var key:="train_"+str(n)+"_"+str(slot)
    var hot:bool=(owned or page=="album") and s.lobby._action(key,Rect2(x,y,w,h))
    if owned:s._rect(x-5,y-5,w+10,h+10,Color(tone,.14 if stars==5 or hot else .04),12)
    s._rect(x,y,w,h,NIGHT,8,WHITE if hot else tone,3 if stars==5 or hot else 2)
    s.lobby.portrait(n,Rect2(x+5,y+5,w-10,w-10),WHITE if owned else Color("64728a"),stars)
    s._rect(x+3,y+w*.85,w-6,h-w*.85-3,NIGHT,3)
    s._rect(x+3,y+w*.85,w-6,4,tone,0)
    s._rect(x+5,y+5,w*.245,w*.17,tone,3)
    s._txt("%02d"%n,x+w*.135,y+w*.097,int(w*.12),NIGHT,s.digits,1)
    if fresh:
        s._rect(x+w-61,y+5,56,30,AMBER,3)
        s._txt("新卡",x+w-33,y+19,18,NIGHT,s.bold,1)
    _stars(s,x+w*.5,y+w*.95,stars,w*.047,tone)
    s._txt(Roster.player_name(Roster.home_id(n)),x+w*.5,y+w*1.105,int(w*.129),WHITE if owned else MUTED,s.bold,1)
    s._txt(note,x+w*.5,y+w*1.26,int(w*.096),tone,s.bold,1)

func _results(s)->void:
    var c:Color=TONES[best-3]
    _dust(s,c,80)
    s._txt("招募完成",800,76,43,WHITE,s.lobby.headline,1)
    var total:=0
    for i in receipt.size():
        var card:Dictionary=receipt[i]
        total+=card.points
        var solo:=receipt.size()==1
        var w:=352. if solo else 205.
        var x:=624. if solo else 213.+i%5*242.
        var y:=182. if solo else 145.+floori(i/5.)*302.
        var step:=smoothstep(0.,.25,clock-i*.067)
        if step>0.:
            _card(s,card.shirt,card.stars,x,y+31.*(1.-step),w,"训练点 +%d"%card.points,i,card.fresh)
    var fresh_count:=0
    for card in receipt:
        if card.fresh:fresh_count+=1
    var line:="训练点 +%d"%total
    if fresh_count>0:line+="    新球衣 ×%d"%fresh_count
    s._txt(line+"    ·    点击卡片升级对应球员",800,736. if receipt.size()==1 else 764.,22,c,s.bold,1)
    _button(s,"scout_exit","返回大厅",212,805,236,64,false,22)
    _button(s,"show_cards","逐张查看" if receipt.size()>1 else "查看球员",464,805,265,64,false,22)
    _button(s,"try_kit","试穿 %02d 号球衣"%highlight.shirt,745,805,306,64,false,22)
    _button(s,"continue","继续招募",1067,805,320,64,true,25)
    if clock<.29:s.draw_rect(Rect2(0,0,1600,900),Color(c,.68*s.g.preferences.motion*(1.-clock/.29)))



func _album(s)->void:
    var count:=0
    for n in Roster.HOME:
        for k in [3,4,5]:
            if s.g.scout.copies(n,k)>0:count+=1
    for i in 3:_button(s,"tier"+str(i+3),TITLES[i]+"  "+str(i+3)+" 星",98.+i*185,129,168,56,tier==3+i)
    s._txt("已收集   %d / 39"%count,1491,156,25,AMBER,s.bold,2)
    for i in 13:
        var n:int=Roster.HOME[i]
        var num:int=s.g.scout.copies(n,tier)
        _card(s,n,tier,101.+i%7*203,222.+floori(i/7.)*297,182,"持有 ×%d"%num if num>0 else "未收集",i,false,num>0)
    s._txt("点击球员卡试穿专属球衣   ·   球衣只改变外观，所有球员均可直接上场",800,836,22,MUTED,s.text_font,1)

func _history(s)->void:
    var st=s.g.scout
    var pages:=maxi(1,ceili(st.history.size()/10.))
    s._txt("累计 %d 抽     /     显示最近 50 抽"%st.total,205,161,25,MUTED,s.bold)
    if not st.total:s._txt("还没有招募记录",800,434,37,MUTED,s.bold,1)
    for i in 10:
        var j:=i+sheet*10
        if j>=st.history.size():break
        var card:Dictionary=st.history[j]
        var y:=239.+i*53
        s.lobby._rule(205,y-26,1190,LINE)
        s._txt("第 %d 抽"%(st.total-j),236,y,20,MUTED,s.text_font)
        s._txt(ROLES[st.BANNERS.find(card.banner)],393,y,19,MUTED,s.bold)
        _stars(s,541,y,card.stars,11,TONES[card.stars-3])
        s._txt("%02d    %s"%[card.shirt,Roster.player_name(Roster.home_id(card.shirt))],724,y,24,WHITE,s.bold)
        s._txt("首次" if card.fresh else "重复",997,y,21,AMBER if card.fresh else MUTED,s.bold)
        s._txt("训练点  +%d"%card.points,1355,y,22,WHITE,s.bold,2)
    if sheet>0:_button(s,"newer","上一页",507,786,181,59)
    if sheet+1<pages:_button(s,"older","下一页",912,786,181,59)
    s._txt("%d / %d"%[sheet+1,pages],800,815,24,WHITE,s.bold,1)

func _info(s)->void:
    var st=s.g.scout
    var name:=Roster.player_name(Roster.home_id(st.featured))
    s._txt("%s   /   %02d 号%s"%[st.NAMES[st.BANNERS.find(st.featured)],st.featured,name],184,174,36,AMBER,s.bold)
    for i in 3:
        var y:=251.+i*76
        var k:=2-i
        var c:Color=TONES[k]
        s.lobby._rule(180,y-38,1240,LINE)
        _stars(s,298,y,k+3,15,c)
        s._txt(TITLES[k],465,y,26,c,s.bold)
        s._txt("基础概率   %d%%"%[86,12,2][k],679,y,24,WHITE,s.bold)
        var rewards=s.g.scout.REWARDS
        s._txt("首次 +%d 点     重复 +%d 点"%[rewards[0][k],rewards[1][k]],1032,y,24,MUTED,s.bold)
    var lines=[
        "三个主题、单抽与十连共享进度。连续 9 抽没有四星及以上，第 10 抽至少四星。",
        "连续 49 抽没有五星，第 50 抽必得五星。获得对应星级或更高星级后，计数重新开始。",
        "五星有 50%% 概率为%s，其余 12 人平分另 50%%。若未抽中，下一张五星必为当时所选的精选球员。"%name,
        "三星、四星均为 13 人等概率。每种卡首次收集解锁球衣，训练点直接发给卡面球员。",
        "初始赠送 20 张券。单机比赛胜利得 3 张，落败得 1 张。训练完成且至少成功 1 球得 1 张。",
        "每抽消耗 1 张招募券。招募记录和保底进度自动保存在本机。"]
    for i in lines.size():s.lobby._value(lines[i],186,503+i*54,1230,23,WHITE,s.text_font,0)

func render(s)->void:
    if not shade:
        shade=s._gradient([0.,.26,.49,.71,1.],[Color("030812c9"),Color("030812a0"),Color("03081210"),Color("03081200"),Color("03081200")])
        fade=s._gradient([0.,.41,.72,1.],[Color("03081229"),Color("03081200"),Color("07132382"),Color("030812fd")])
    s.draw_rect(Rect2(-s.origin/s.unit,s.size/s.unit),NIGHT)
    if page!="banner":
        s.draw_texture_rect(KEYS[s.g.scout.BANNERS.find(s.g.scout.featured)],Rect2(0,0,1600,900),false,Color(.46,.55,.68,.18))
        s.draw_texture_rect(fade,Rect2(0,0,900,1600),false,Color.WHITE,true)
    match page:
        "banner":_banner(s)
        "reveal":_reveal(s)
        "card":_spotlight(s)
        "result":_results(s)
        "album":_album(s)
        "history":_history(s)
        "info":_info(s)
    if page not in ["reveal","result","card"]:_bar(s)


