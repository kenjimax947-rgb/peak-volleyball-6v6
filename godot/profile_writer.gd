extends RefCounted
## The roster and the training ledger are small local files. Keep a version
## per path, so an older game window cannot overwrite a more recent save.
var revisions:Dictionary={}
var conflicts:Dictionary={}
const RETRY_WINDOW_US:=20000

func _revision(path:String)->String:
    if FileAccess.file_exists(path):
        var digest:=FileAccess.get_sha256(path)
        return digest if not digest.is_empty() else "unreadable"
    if DirAccess.get_files_at(path.get_base_dir()).has(path.get_file()):return "unreadable"
    return "missing"

func observe(path:String)->void:
    revisions[path]=_revision(path)
    conflicts.erase(path)

func _other_writer(path:String)->int:
    # Each live writer creates its own pending file BEFORE checking for its
    # peers. If another writer already renamed its file, the revision check
    # below detects the commit. A crashed process never holds a permanent lock.
    var stem:=path.get_file()+"."
    var first:=0
    for file in DirAccess.get_files_at(path.get_base_dir()):
        if not file.begins_with(stem) or not file.ends_with(".pending"):continue
        var pid_text:=file.trim_prefix(stem).trim_suffix(".pending")
        if not pid_text.is_valid_int():continue
        var pid:=int(pid_text)
        if pid<=0 or pid==OS.get_process_id():continue
        # Windows may not expose another instance as a child process.
        # A newly-created file must be treated as live even then.
        var when:=FileAccess.get_modified_time(path.get_base_dir().path_join(file))
        var age:=Time.get_unix_time_from_system()-when
        if when==0 or absf(age)<60. or OS.is_process_running(pid):
            if first==0 or pid<first:first=pid
    return first

func _write(data:ConfigFile,path:String,backup:String,stage:String)->bool:
    var deadline:=0
    var digest:=""
    var staged:=false
    var peer:=0
    while true:
        if not staged and peer==0:
            if data.save(stage)!=OK:return false
            var verify:=ConfigFile.new()
            if verify.load(stage)!=OK or verify.encode_to_text()!=data.encode_to_text():return false
            digest=_revision(stage)
            if digest in ["missing","unreadable"]:return false
            staged=true
        peer=_other_writer(path)
        if peer==0 and staged:break
        # Only the lowest PID keeps its stage visible. Peers withdraw and
        # wait for a clear directory before staging again. Even the winner
        # must see no other pending writers and recheck the disk revision.
        if deadline==0:deadline=Time.get_ticks_usec()+RETRY_WINDOW_US
        if Time.get_ticks_usec()>=deadline:return false
        if peer==0:continue
        if staged and peer<OS.get_process_id():
            if DirAccess.remove_absolute(stage)!=OK:return false
            staged=false
        OS.delay_usec(500)
    var disk:=_revision(path)
    if disk=="unreadable":return false
    # A draw or reward in two windows can result in identical bytes. A
    # changed revision still means the second receipt cannot be confirmed.
    if disk!=revisions.get(path,"missing"):
        conflicts[path]=true
        return false
    if disk==digest and backup=="":
        conflicts.erase(path)
        return true
    if backup!="" and DirAccess.copy_absolute(path,backup)!=OK:return false
    if DirAccess.rename_absolute(stage,path)!=OK:return false
    revisions[path]=digest
    conflicts.erase(path)
    return true

func commit(data:ConfigFile,path:String,backup:String)->bool:
    var stage:=path+".%d.pending"%OS.get_process_id()
    var saved:=_write(data,path,backup,stage)
    if FileAccess.file_exists(stage):DirAccess.remove_absolute(stage)
    return saved

