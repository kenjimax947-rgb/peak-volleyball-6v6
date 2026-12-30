extends "res://qa/quickplay.gd"
## Trace the actual wall height and hand-to-ball distance after each set.
var guards:=[]
var contacts:=0
var samples:=0
var strikes:=0
var prev_id:=-1
var verbose:=false
var calls:={}
var hand_max:=.0
var high_wall:=0
var saved:=0
var pending:=false
func init_flags()->void:
    super.init_flags()
    verbose="trace" in OS.get_cmdline_user_args()
    g.match_length=11 if "medium" in OS.get_cmdline_user_args() else 5

func drive()->void:
    var id:int=g.ball.flight_id
    if id!=prev_id:
        prev_id=id
        if pending and g.last_kind=="block" and g.last_team==1:
            contacts+=1
            if g.ball.position.y>3.34:high_wall+=1
        if pending and g.last_team==1 and g.last_kind in ["dig","dive"]:saved+=1
        pending=false
        if g.last_team==0 and g.last_kind=="set" and g.cpu.receiver==g.active:
            guards=g.cpu.wall.duplicate()
            var code:int=g.tactics.route
            calls[code]=calls.get(code,0)+1
        if g.last_kind=="spike" and g.last_touch==g.active:
            strikes+=1
            pending=true
            var rec:Dictionary=g.strike_log.back()
            var path:Dictionary=Air.outgoing(rec.at,rec.v,rec.spin)
            var row:=[]
            for who in guards:
                var player=g.athletes[who]
                var hand:Vector3=player.joints_now[1]
                var gap:float=hand.distance_to(path.net)
                if player.blocking and player.airborne:
                    hand_max=maxf(hand_max,hand.y)
                    samples+=1
                if verbose:row.append([who,player.position.snappedf(.01),hand.snappedf(.01),snappedf(gap,.01)])
            if verbose:print("NET ",path.net.snappedf(.01)," strike ",rec.at.snappedf(.01)," ",row)
    super.drive()

func done()->void:
    print("WALL ",strikes," attacks, ",contacts," blocks incl. ",high_wall," over 3.34 m, ",saved," digs. ",samples," jump attempts, max hand ",snappedf(hand_max,.01)," m. Routes ",calls)
    if g.human.jump_level>=160 and strikes>=3:check(hand_max>4.1,"actually contested by a high block")
    await super.done()
