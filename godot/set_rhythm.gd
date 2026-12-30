extends RefCounted
## Variations within the setter's existing spoken routes. A call commits an
## offset and a tempo, not a live target. Only launched sets enter memory.
const Air=preload("res://air.gd")
const FLAT=1
const QUICK=2
const BACK=3
const HIGH=4
const PIPE=5
# Label, spoken route, offset from its regular contact (metres), seconds,
# minimum pass quality and preference on a clean pass.
const PIN=["平拉开",FLAT,Vector3.ZERO,.0,.0,.41]
const INSIDE=["内收半高",FLAT,Vector3(1.09,-.052,.24),.185,.61,.29]
const LIFT=["开网高球",HIGH,Vector3(.18,-.029,.39),.045,.0,-.06]
const SAFE=["四号位高球",HIGH,Vector3.ZERO,.0,.0,.34]
const HIGH_IN=["内收高球",HIGH,Vector3(.91,-.023,.16),-.108,.0,.19]
const QUICK_FRONT=["近体快",QUICK,Vector3.ZERO,.0,.0,.35]
const QUICK_WIDE=["短平快",QUICK,Vector3(-.84,-.034,.083),.058,.76,.22]
const BACK_FAST=["快速背传",BACK,Vector3.ZERO,.0,.0,.38]
const BACK_IN=["内收背传",BACK,Vector3(-1.14,-.047,.19),.159,.6,.28]
const BACK_HIGH=["背后高球",BACK,Vector3(-.24,-.077,.55),.353,.0,.015]
const CENTRE=["中路后攻",PIPE,Vector3.ZERO,.0,.0,.29]
const LEFT=["左翼后攻",PIPE,Vector3(-1.92,.0,.14),.159,.0,.14]
const RIGHT=["右翼后攻",PIPE,Vector3(2.08,.0,.16),.105,.0,.15]
const BIC=["快节奏后攻",PIPE,Vector3(.84,.015,.035),-.14,.78,.13]
const RECOVER=["调整后攻",PIPE,Vector3(-.95,.0,.44),.245,.0,-.18]
const SHAPES={
    FLAT:[PIN,INSIDE,LIFT],
    QUICK:[QUICK_FRONT,QUICK_WIDE],
    BACK:[BACK_FAST,BACK_IN,BACK_HIGH],
    HIGH:[SAFE,HIGH_IN,LIFT],
    PIPE:[CENTRE,LEFT,RIGHT,BIC,RECOVER]
}

var current:Array=[]
var _history:={}

func begin()->void:
    clear()
    _history.clear()

func clear()->void:
    current=[]

func commit(p)->void:
    if current.is_empty():return
    var recent:Array=_history.get(p.member_id,[])
    recent.push_front(current)
    if recent.size()>3:recent.pop_back()
    _history[p.member_id]=recent

func _familiarity(p,shape:Array)->float:
    var recent:Array=_history.get(p.member_id,[])
    var cost:=.0
    for i in recent.size():
        if recent[i][0]==shape[0]:cost+=[.81,.32,.11][i]
    return cost

func adjust(at:Vector3)->Vector3:
    return at if current.is_empty() else at+current[2]

func timing(seconds:float)->float:
    return seconds if current.is_empty() else seconds+current[3]

func stalled(g,b)->bool:
    # Count actual swings stuffed by the opposite front row in THIS rally.
    # A teammate's attack, a ball through to a digger or the next whistle
    # ends the sequence. A request alone can never trigger this read.
    if b.team!=0 or g.mode!="match" or g.networked or g.autopilot or g.learning:return false
    if g.touch_total<7 or g.athletes[b.setter].human:return false
    var log:Array=g.strike_log
    var returned:=0
    var first:=maxi(0,log.size()-g.touch_total)
    for index in range(log.size()-2,first-1,-1):
        var attack:Dictionary=log[index]
        if attack.id>=6 or attack.move not in ["spike","tip"]:continue
        var rebound:Dictionary=log[index+1]
        if attack.id!=g.active or rebound.id<6 or rebound.move!="block":break
        returned+=1
        if returned>=2:return true
    return false

func outlet(g,b,choice:Dictionary)->Dictionary:
    if choice.who!=g.active or not stalled(g,b):return choice
    # Ignore the bonus a repeated ball call gives the marked hitter. An
    # exhausted or unavailable alternative must still lose the comparison.
    var choices:Array=b.scan.options(g,b)
    if choices.is_empty():return choice
    for play in choices:
        if play.who==g.active:continue
        if play.score<choices[0].score-.8:break
        if g.athletes[play.who].airborne or g.athletes[play.who].action=="dive":continue
        play.reason="连续被拦换点"
        return play
    return choice

func choose(g,b)->int:
    clear()
    if g.mode!="match" or g.learning or g.autopilot or g.networked or b.team!=0:return b.route
    if b.hitter!=g.active or b.hitter<0 or g.athletes[b.setter].human:return b.route
    var p=g.athletes[b.hitter]
    if not p.human or p.shirt_id>=12:return b.route
    var last_time:=maxf(.0,g.cpu.arrival-g.clock)
    var best:=-INF
    var strain:=maxf(1.-b.pass_quality,smoothstep(1.64,2.88,b.origin.z))
    var options:Array=SHAPES[b.route]
    # A dive beyond the right antenna can leave no path to the left pin.
    # On a controlled pass, consider a slower ball on the reachable wing.
    if b.route==HIGH and p.position.x>2.25 and b.origin.x<2.4 and strain<.48:
        options=options+[BACK_HIGH]
    # Keep the regular route as a last resort. A late request still has to
    # pass the ordinary gap / release quality check in SetterBook.release().
    current=options[0]
    for shape in options:
        if b.pass_quality<shape[4]:continue
        var code:int=shape[1]
        var at:Vector3=b._contact(code,b.origin)+shape[2]
        var dest:Vector3=b._foot(at)
        var move:=Air.horizontal(dest-p.position).length()
        var reach:float=b._tempo(code,Air.horizontal(at-b.origin).length(),.9)+shape[3]
        var slack:float=last_time+reach-.47-(move/(6.2*p.speed_factor())+.15)
        if p.action=="dive":slack-=maxf(.12,.84-p.swing)
        if p.airborne or p.prep>=.0:slack-=.4
        if slack<.0:continue
        # On a narrow pass the inside ball could send the hitter into the
        # setter or the quick screen. Leave room for their final plant.
        if code in [FLAT,HIGH,BACK]:
            if Air.horizontal(dest-b.origin).length()<1.21:continue
            if code==FLAT and absf(dest.x-b._foot(b._contact(QUICK,b.origin)).x)<.99:continue
        var heat:float=b.scan._block(g,0,at.x,code==QUICK)
        var score:float=shape[5]-.079*move-.93*heat-_familiarity(p,shape)
        score-=1.56*maxf(.0,.27-slack)
        # A ball pulled deep or a tiring runner favours an extra beat. When
        # the setter is close to the net, race the middle to an exposed pin.
        if code==HIGH or shape==BACK_HIGH:score+=.69*strain+.36*p.fatigue()
        elif code in [FLAT,BACK]:score-=.35*strain
        elif shape==RECOVER:score+=.63*strain+.28*p.fatigue()
        elif shape==BIC:score+=.19*(1.-strain)-.35*p.fatigue()
        if score>best:
            best=score
            current=shape
    return current[1]
