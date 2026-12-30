extends RefCounted
## The player commits at button-down. The set is never rescheduled and
## these adjustments only apply after a real palm or forearm contact.
const Air=preload("res://air.gd")
const EARLY:="提前抢拍"
const HIGH:="追高击球"
const DROP:="下坠击球"
const OPEN:=.220
const HIGH_START:=.165
const DROP_START:=.111
const CLOSE:=.055

static func window(lead:float)->String:
    if lead>HIGH_START:return EARLY
    if lead>=DROP_START:return HIGH
    return DROP

static func shape(combo:Array,timing:String)->Array:
    if timing=="":return combo
    var v:Vector3=combo[0]
    var spin:Vector3=combo[1]
    var right:=v.cross(Vector3.UP).normalized()
    if right.is_zero_approx():return combo
    # Meet the rising contact early for a flatter drive. At the high
    # point press over the ball. A later wrist roll trades pace for dip.
    match timing:
        EARLY:
            v=v.rotated(right,.026)*1.045
            spin+=right*5.
        HIGH:
            v=v.rotated(right,-.012)*1.02
            spin-=right*3.
        DROP:
            v=v.rotated(right,.052)*.895
            spin-=right*15.
    return [v.limit_length(Air.MAX_SPEED),spin.limit_length(Air.MAX_SPIN)]
