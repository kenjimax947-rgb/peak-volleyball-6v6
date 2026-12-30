extends "res://qa/play.gd"
## --headless --fixed-fps 60 --script qa/set_match.gd -- 12 match 1 714238 quiet
## The normal test player handles all other inputs. Select a set during the
## first pass, tap once and leave the feet to the normal assist. No warps.
var last_in:=-1
var last_out:=-1
var last_hit:=-1
var calls:=0
var sent:=0
var links:=0
var adjusted:=0
var selected:=-1
var sent_time:=.0
var seen_zone:={}
var lane_log:=[]

func init_flags()->void:
    super.init_flags()
    var args:=OS.get_cmdline_user_args()
    g.match_length=25 if "long" in args else (11 if "medium" in args else 5)

func drive()->void:
    var book=g.tactics
    var id:int=g.ball.flight_id
    if book.incoming(g):
        walk(Vector3.ZERO)
        if last_in!=id and g.cpu.arrival-g.clock<1.91:
            last_in=id
            selected=1+calls%5
            calls+=1
            tap(KEY_0+selected)
            click(MOUSE_BUTTON_RIGHT)
            check(book.selected==selected,"key selected correct route")
            check(book.hitter!=g.active and book.hitter in range(6),"selected a team-mate")
            if book.hitter in range(6):
                var runner=g.athletes[book.hitter]
                check(runner.shirt_id<12 and (runner.zone in [1,5,6])==(book.route==5),"legal candidate")
            seen_zone[g.human.zone]=true
            if report:print("call ",selected," zone=",g.human.zone," at=",g.cpu.predicted.snappedf(.01)," hitter=",book.hitter," from=",g.human.position.snappedf(.01))
        return
    if book.flying(g) and id!=last_out:
        sent+=1
        last_out=id
        sent_time=g.clock
        if book.used!=selected:adjusted+=1
        check(book.hitter==g.cpu.receiver,"coach kept the selected target")
        if report:print("set ",book.used," ",book.note," to=",book.target.snappedf(.01)," t=",snapped(book.duration,.01)," attacking #",g.athletes[book.hitter].number())
    if book.completed and last_out!=last_hit:
        last_hit=last_out
        links+=1
        check(g.last_touch==book.hitter and g.last_kind in ["spike","tip"],"teammate actually attacked")
        lane_log.append(book.used)
        if report:print("link ",book.used," ",g.last_kind," t=",snapped(g.clock-sent_time,.01)," at=",g.ball.position.snappedf(.01))
    super.drive()

func done()->void:
    print("Setter got ",calls," passes, delivered ",sent,", adjusted ",adjusted,", teammate attacked ",links,", routes ",lane_log," zones ",seen_zone.keys())
    check(g.mode=="match" and num in [12,1] and g.jersey==num and g.human.shirt_id==1,"match with selected setter #%d"%num)
    check(calls>=1 and sent>=1 and links>=1,"setter built a live attack")
    check(g.tactics.deliveries==sent and g.tactics.connections==links and g.tactics.points<=links,"match statistics agree with observed attacks")
    if g.match_length==25:
        check(g.tactics.routes_used.size()==5 and seen_zone.size()==6,"all five calls and all six setter rotations")
    await super.done()
