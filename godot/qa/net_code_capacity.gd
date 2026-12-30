extends "res://qa/net_code_pair.gd"
## -- exchange=C:/path/fresh.txt
## External guests should finish the overflow probe before the final ready.

func capacity_test()->void:
    n.choose("wan")
    n.nickname="青禾"
    n.pin="0816"
    n.choose("host")
    if not await wait_for("create",func():return n.page=="room" and n.invite!="",60):return
    n.apply_level(0,23)
    n.apply_level(1,99999)
    check(n.hosting and n.internet and n.locked and valid_code(n.invite),"locked WAN host")
    check(n.levels==[23,99999],"team levels")
    if failures:return
    var file:=FileAccess.open(exchange,FileAccess.WRITE)
    if file==null:
        check(false,"cannot write exchange")
        return
    file.store_line(n.invite)
    file.close()
    print("CAPACITY CREATED")

    # Reserve at least 25 seconds of the overall budget for a disconnect.
    var overall:=deadline
    deadline=overall-25000
    if not await wait_for("ready",func():return n.members.size()==12 and n.can_start(),75):return
    deadline=overall
    var seats:={}
    for id in n.members:
        var slot:int=n.members[id].slot
        check(slot>=0 and slot<12 and not seats.has(slot),"unique seat")
        seats[slot]=id
    check(n.members.has(n.me) and seats.size()==12,"host and eleven guests")
    if failures:return
    n.choose("start")
    check(n.page=="play" and n.court!=null and n.owners==seats,"full court launch")
    if failures:return
    check(n.court.pilots.size()==12 and n.court.athletes.size()==12,"twelve human pilots")
    for athlete in n.court.athletes:
        check(athlete.human and athlete.jump_level==n.levels[athlete.team],"human and level")
    if failures:return
    print("CAPACITY START players=12")
    if not await wait_for("takeover",func():return n.page=="play" and n.members.size()==11 and n.owners.size()==11,100):return
    check(n.members.has(n.me) and n.court.pilots.size()==11,"host and ten guests remain")
    for slot in seats:
        var id:int=seats[slot]
        var present:bool=n.members.has(id)
        check(n.court.pilots.has(id)==present,"pilot membership")
        check(n.court.athletes[slot].human==present,"vacated seat under AI control")
        check(n.owners.get(slot)==id if present else not n.owners.has(slot),"remaining seat ownership")

func run()->void:
    host=true
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("exchange="):exchange=arg.trim_prefix("exchange=")
    await setup()
    tap(KEY_N)
    n=g.online
    check(exchange.is_absolute_path(),"absolute exchange path required")
    if failures==0:
        deadline=Time.get_ticks_msec()+100000
        await capacity_test()
    print("CAPACITY ", "PASS" if failures==0 else "FAIL")
    await stop_pair()
