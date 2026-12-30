extends SceneTree
## Two headless processes share a new temporary profile during this test only.
const Game=preload("res://match.gd")
func _initialize()->void:
    run.call_deferred()

func run()->void:
    for i in 3:await process_frame
    var dir:=OS.get_user_data_dir().replace("\\","/").to_lower()
    var args:=OS.get_cmdline_user_args()
    print("RACE ",args," ",dir)
    if "/star32-race-" not in dir or args.size()!=1 or args[0] not in ["1","10"]:
        quit(2)
        return
    var shared:=OS.get_environment("VOLLEY_QA_RACE").replace("\\","/")
    if "/star32-race-" not in shared.to_lower() or not dir.begins_with(shared.to_lower()+"/"):
        quit(2)
        return
    var me:=args[0]
    var other:="10" if me=="1" else "1"
    var g=Game.new()
    g.phase="menu"
    g.market.page="banner"
    for iteration in 72:
        var file:=shared.path_join("test_%d.cfg"%iteration)
        var path:=shared.path_join("step_%d_"%iteration)
        g.writer.observe(file)
        var config:=ConfigFile.new()
        var value:="same" if iteration%2==1 else me
        config.set_value("writer","player",value)
        var go:=ConfigFile.new()
        if go.save(path+me)!=OK:
            g.free()
            quit(3)
            return
        var until:=Time.get_ticks_msec()+12500
        while not FileAccess.file_exists(path+other) and Time.get_ticks_msec()<until:
            if iteration%3==2:OS.delay_usec(60)
            else:await process_frame
        if not FileAccess.file_exists(path+other):
            g.free()
            quit(4)
            return
        if iteration%3==0 and me=="1":OS.delay_msec(12)
        if iteration%3==1 and me=="10":OS.delay_msec(12)
        var written:bool=g.writer.commit(config,file,"")
        print("WRITE ",iteration," ",me," ",int(written))
        if written:
            var decoded:=ConfigFile.new()
            if decoded.load(file)!=OK or decoded.get_value("writer","player","")!=value:
                g.free()
                quit(5)
                return
    g.free()
    quit(0)

