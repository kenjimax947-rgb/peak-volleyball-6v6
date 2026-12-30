extends "res://qa/play.gd"
## Full match, normal controls. No edits to the score, ball, roster or stamina.
var history:=[]
var bench_at:=100.
var reserve_at:=100.
var back_at:=100.
var previous_point:=-1

func init_flags()->void:
    super.init_flags()
    g.match_length=11

func switch_player()->void:
    tap(KEY_ESCAPE)
    tap(KEY_R)
    tap(KEY_ENTER)
    tap(KEY_ESCAPE)
    tap(KEY_ESCAPE)
    num=g.jersey
    check(not g.paused_play and g.human.number()==num,"control followed substitution")

func drive()->void:
    if g.phase=="ready" and previous_point!=count:
        previous_point=count
        var original:float=g.stamina.value(3)
        var reserve:float=g.stamina.value(17)
        history.append([count,g.jersey,snappedf(original,.01),snappedf(reserve,.01)])
        if count==4:
            bench_at=original
            check(bench_at<99. and reserve==100.,"natural fatigue before first substitution")
            switch_player()
            check(num==17 and g.human.member_id==17,"take over #17")
        if count==6:
            back_at=original
            reserve_at=reserve
            check(back_at>bench_at and reserve_at<100.,"starter rested while reserve played")
            switch_player()
            check(num==9 and g.human.member_id==3 and is_equal_approx(g.stamina.value(3),back_at),"return with recovered stamina")
    super.drive()

func done()->void:
    print("Before each serve [point, shirt, starter stamina, reserve stamina] ",history)
    check(back_at>bench_at and reserve_at<100. and num==9,"full substitution cycle")
    await super.done()
