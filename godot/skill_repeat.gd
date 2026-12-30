extends RefCounted
## Optional repeat on the extra-points screen. The first press is handled
## by the ordinary one-rank transaction; repeating never batches a debit.
const ADD=[KEY_ENTER,KEY_SPACE,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]
const REMOVE=[KEY_MINUS,KEY_KP_SUBTRACT]
var source:=""
var key:=0
var button:=""
var shirt:=-1
var skill:=-1
var step:=0
var age:=.0
var next:=.0
var checkpoint:=.0

func arm(g,code:String,index:int,delta:int)->void:
    source=""
    if not g.growth.bonus_edition:return
    if g.pad.active and g.pad.held.has(JOY_BUTTON_A):source="pad"
    elif Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):source="mouse"
    else:
        for k in (ADD if delta>0 else REMOVE):
            if Input.is_key_pressed(k):
                source="keyboard"
                key=k
                break
    if source=="":return
    button=code
    skill=index
    shirt=g.jersey
    step=delta
    age=.0
    next=.42
    checkpoint=.95

func down(g)->bool:
    if g.phase!="menu" or not g.upgrading or g.pause_panel!="" or g.jersey!=shirt or g.stat_focus!=skill:return false
    match source:
        "pad":return g.pad.active and g.pad.held.has(JOY_BUTTON_A) and g.pad.menu.focus==button
        "mouse":return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and g.screen.selected==button
        "keyboard":return Input.is_key_pressed(key)
    return false

func finish(g)->void:
    if source=="":return
    source=""
    if g.growth_unsaved:g._save()

func tick(g,delta:float)->void:
    if source=="":return
    if not down(g):
        finish(g)
        return
    age+=delta
    if age<next:return
    if not g.growth.adjust(shirt,skill,step):
        finish(g)
        return
    next=maxf(age,next+lerpf(.084,.017,smoothstep(.54,1.9,age)))
    g.stat_flash=.19
    g.growth_unsaved=true
    if age>=checkpoint:
        g._save()
        checkpoint=age+.65
