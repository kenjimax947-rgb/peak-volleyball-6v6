extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/high_wall.gd -- [seed] [trace] [fast]
## Only input is one R per feed. Read impacts, hands and feet from the real
## simulation. A return must travel to the other court, a kill must land.
const Air=preload("res://air.gd")
const Growth=preload("res://growth.gd")
var game_seed:=714238
var trace:=false
var pairs:=4

func feed(level:int,i:int)->Dictionary:
    for tick in 390:
        if g.phase=="ready":break
        await physics_frame
    var tag:="Lv%d ball%d"%[level,i+1]
    check(g.phase=="ready" and g.attempts==i,tag+" waiting for R")
    var low:bool=i%2==0 or level==0
    var base:int=g.strike_log.size()
    tap(KEY_R)
    check(g.phase=="live" and g.assist.block_queued,tag+" R queued")
    var at:=.0
    var net:=.0
    var peak:=.0
    var palm:=.0
    var contact:=.0
    var lead:=.0
    var returned:=false
    var dx:=INF
    var predictor:=.0
    var fixed:=-1.
    for tick in 900:
        await physics_frame
        var p=g.human
        if p.blocking:
            if fixed<0.:
                fixed=p.jump_power
                lead=g.cpu.wall_at-g.clock
            check(is_equal_approx(fixed,p.jump_power),tag+" jump commitment")
            if p.airborne:
                peak=maxf(peak,p.position.y)
                for j in [0,1,2,6,7,8]:palm=maxf(palm,p.joints_now[j].y)
        while base<g.strike_log.size():
            var hit:Dictionary=g.strike_log[base]
            base+=1
            if hit.id>=6 and hit.move in ["spike","tip"]:
                at=hit.at.y
                var path:=Air.outgoing(hit.at,hit.v,hit.spin)
                if path.cross:
                    net=path.net.y
                    dx=absf(path.net.x-p.position.x)
                    predictor=path.net.y-palm
            if hit.id==g.active and hit.move=="block":
                contact=hit.at.y
                check(at>0. and hit.part in range(12) and hit.gap<.005 and hit.incoming.z>0.,tag+" actual hand or arm contact")
        if contact>0. and g.last_touch==g.active and g.ball.position.z< -Air.R:returned=true
        if g.phase in ["dead","end"]:break
    check(g.phase=="dead",tag+" rally resolved")
    var kill:bool=contact>0. and g.last_floor.is_finite() and g.winner==0 and g.last_touch==g.active and g.last_kind=="block" and g.last_floor.z<0. and Air.in_bounds(g.last_floor)
    if low:check(peak<1.13,tag+" regular attack uses low jump")
    if not low and contact>0.:check(contact>2.75+.63*Growth.jump_bonus(level),tag+" actual elevated interception")
    if trace:
        print("%s lead=%.3f feet=%.2f hand=%.2f attack=%.2f projected_net=%.2f dx=%.2f dy=%.2f block=%.2f return=%s kill=%s "%[tag,lead,peak,palm,at,net,dx,predictor,contact,returned,kill],g.outcome)
    return {"feet":peak,"hand":palm,"hit":at,"net":net,"lead":lead,"contact":contact,"returned":int(returned or kill),"kill":int(kill)}

func measure(level:int)->Dictionary:
    if g.phase!="menu":g.show_menu()
    train_to(3,2,level)
    g.menu_action("shirt3")
    g.menu_action("mode4")
    g.rng.seed=game_seed
    tap(KEY_ENTER)
    await physics_frame
    check(g.human.jump_level==level and is_equal_approx(g.human.block_scale,1.),"change only jump")
    var totals:=[{"hits":0,"touch":0,"return":0,"kill":0},{"hits":0,"touch":0,"return":0,"kill":0}]
    for i in 2*pairs:
        var r:Dictionary=await feed(level,i)
        var row:Dictionary=totals[i%2]
        row.hits+=int(r.hit>0.)
        row.touch+=int(r.contact>0.)
        row["return"]+=r.returned
        row.kill+=r.kill
        for field in ["feet","hand","hit","net","lead"]:
            row[field]=row.get(field,.0)+r[field]/float(pairs)
    for i in 2:
        var t:Dictionary=totals[i]
        print("Lv%d %s n=%d lead=%.3f feet=%.2f hands=%.2f attack=%.2f net=%.2f hits=%d blocks=%d returns=%d kills=%d"%[level,"high" if i else "regular",pairs,t.lead,t.feet,t.hand,t.hit,t.net,t.hits,t.touch,t["return"],t.kill])
        check(t.hits>=ceili(.75*pairs),"actual attacks Lv%d group%d"%[level,i])
    # A floor collision can set phase to dead in the physics callback.
    # Give the production event consumer one tick to post the final point.
    await physics_frame
    check(g.block_touches==totals[0].touch+totals[1].touch and g.block_points==totals[0].kill+totals[1].kill,"counters Lv%d %d/%d contacts, %d/%d kills"%[level,g.block_touches,totals[0].touch+totals[1].touch,g.block_points,totals[0].kill+totals[1].kill])
    if level>0:
        var extra:=Growth.jump_bonus(level)
        check(totals[1].feet>totals[0].feet+.60*extra,"height follows jump training")
        check(totals[1].touch>0 and totals[1]["return"]>0,"real high returns Lv%d"%level)
        check(totals[1].lead>totals[0].lead+.07,"early takeoff against high attack")
    return totals[1]

func run()->void:
    var args:=OS.get_cmdline_user_args()
    if args.size() and args[0].is_valid_int():game_seed=int(args[0])
    trace="trace" in args
    if "fast" in args:pairs=2
    await setup()
    var previous:={}
    var high_blocks:=0
    var high_returns:=0
    for lv in [0,60,160,240]:
        var t:Dictionary=await measure(lv)
        if lv>0:
            for field in ["feet","hand","hit","net","lead"]:
                check(t[field]>previous[field]+.02,"increasing "+field+" Lv"+str(lv))
            high_blocks+=t.touch
            high_returns+=t["return"]
        previous=t
    print("Elevated feeds ",3*pairs," physical blocks ",high_blocks," returns ",high_returns)
    check(high_blocks>0 and high_returns>0,"intercept and return a high strike")
    await done()
