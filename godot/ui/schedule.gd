extends RefCounted
## The court itself is the background. Keep all controls inside the same
## centred 16:9 area as the lobby, including on 4:3 and ultrawide displays.
const WHITE=Color("f6faff")
const GOLD=Color("ffda35")
const ICE=Color("53edf4")
const MUTED=Color("a5c0de")
const INK=Color("061732")

func render(s,t)->void:
    var edge:Vector2=s.origin/s.unit
    var first:int=t.cursor-t.cursor%t.PAGE
    var n:int=t.SCHOOLS.size()
    var active:int=t.cursor
    var l=s.lobby
    s._rect(-edge.x,-edge.y,620+edge.x,900+edge.y*2.,Color("05152cf8"),0)
    s._rect(620,-edge.y,3,900+edge.y*2.,Color("84dbff77"),0)
    l.panel(35,34,84,52,GOLD,12)
    s._txt("6V6",77,60,30,INK,l.italic,1)
    s._txt("浙江高校巡回赛",133,58,36,WHITE,l.headline)
    if t.open_all:
        s._txt("%d 关全解锁"%n,579,41,21,GOLD,s.bold,2)
    s._txt("已过 %d / %d"%[t.cleared,n],579,77 if t.open_all else 63,21,ICE,s.bold,2)
    s._rect(41,108,535,5,Color("2b4563"),0)
    if t.cleared>0:s._rect(41,108,535.*t.cleared/n,5,ICE,0)
    for row:int in t.PAGE:
        var index:=first+row
        if index>=n:break
        var y:=134.+row*75.
        var current:bool=index==active
        var passed:bool=t.passed(index)
        var locked:bool=not t.unlocked(index)
        var key:="tour_row_"+str(index)
        var hot:bool=l._action(key,Rect2(32,y,554,65))
        var fill:=Color("204974") if hot else Color("122d4d")
        var fg:=INK if current else WHITE if not locked else Color("c1d2e8")
        l.panel(32,y,554,65,GOLD if current else fill,11,WHITE if hot else Color.TRANSPARENT)
        s._txt("%03d"%(index+1),85,y+32,30,INK if current else ICE if passed else MUTED,l.italic,1)
        s._txt(t.school(index),131,y+31,mini(24,floori(364./t.school(index).length())),fg,s.bold)
        if locked:
            var pt:=Vector2(541,y+33)
            s.draw_arc(pt+Vector2(0,-3),7.,PI,TAU,18,fg,2.6,true)
            s._rect(530,y+30,22,15,fg,3)
            s._rect(539.5,y+34,3,7,GOLD if current else fill,1)
        else:
            s._txt("已过" if passed else "挑战",537,y+32,20,INK if current else ICE,s.bold,1)
    s._button("tour_left","上一页",35,750,147,54)
    s._txt("%02d / %02d"%[1+floori(float(first)/t.PAGE),ceili(float(n)/t.PAGE)],309,777,26,WHITE,s.digits,1)
    s._button("tour_right","下一页",435,750,147,54)
    var pad:bool=s.g.pad.active
    s._txt("上下选关    左右翻页    A 确认    B 返回" if pad else "上下选关    左右键或滚轮翻页",42,852,20,MUTED,s.text_font)
    s._button("tour_current","Y 定位进度" if pad else "定位进度",435,827,147,49,true,false,20)
    l.panel(654,34,709,115,Color("041735ed"),19)
    l.panel(654,34,28,115,GOLD,19)
    s._txt("第 %d 关   /   %s   ·   %s"%[active+1,t.city(active),t.venue(active)],706,65,21,ICE,s.bold)
    s._txt(t.school(active),701,108,mini(37,floori(617./t.school(active).length())),WHITE,l.headline)
    s._button("dismiss","返回大厅",1387,34,166,60,false,false,23)
    l.panel(653,709,902,152,Color("051833f5"),25,Color("54789f"))
    s.draw_texture_rect(t.crest(active),Rect2(673,721,120,120),false)
    s._txt(t.opponent(active),801,759,34,WHITE,l.headline)
    s._txt(t.STYLES[t.style(active)],1003,763,21,ICE,s.bold)
    s._txt(t.HINTS[t.style(active)],802,813,22,MUTED,s.text_font)
    if t.unlocked(active):
        s._button("tour_pick","选择本关",1232,746,270,78,false,true,29)
    else:
        l.panel(1211,746,298,78,Color("233e60"),12)
        s._txt("通过第 %d 关解锁"%active,1360,785,23,MUTED,s.bold,1)

