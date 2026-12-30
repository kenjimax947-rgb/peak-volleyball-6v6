extends SceneTree
## Rebuild the complete notices from the engine used for this export.
func _initialize()->void:
    var lines:=PackedStringArray([
        "巅峰排球 6V6   /   农林主场",
        "本地独立游戏  |  角色与运动数据在 Blender 中制作",
        "",
        "主队校徽来源为浙江农林大学官网「学校标识」。校徽由校方持有，本地游戏与学校无隶属关系。",
        "https://www.zafu.edu.cn/info/1106/32985.htm",
        "校徽独立于下列开源许可。观众席录音来源详见 assets/stands/CREDITS.txt。",
        "",
        "Godot Engine "+str(Engine.get_version_info().string),
        "https://godotengine.org/license/",
        Engine.get_license_text(),
        "Human Base Meshes, v1.4.1 — Blender Studio and community contributors",
        "https://www.blender.org/download/demo-files/",
        "CC0 1.0 Universal  https://creativecommons.org/publicdomain/zero/1.0/",
        "The neutral head and hand topology were adapted for the players. Hair, kit, detail, controls and poses are game-specific.",
        "",
        "Godot Engine third-party notices",
        ""
    ])
    for module in Engine.get_copyright_info():
        lines.append(str(module.name))
        for part in module.parts:
            for file in part.files:lines.append("    "+str(file))
            for author in part.copyright:lines.append("    "+str(author))
            lines.append("    "+str(part.license))
        lines.append("")
    var texts:=Engine.get_license_info()
    for k in texts:
        lines.append(str(k))
        lines.append(str(texts[k]))
    var content:="\n".join(lines)+"\n"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../Windows"))
    for out in ["res://LICENSES.txt","res://../Windows/许可证.txt"]:
        var f:=FileAccess.open(ProjectSettings.globalize_path(out),FileAccess.WRITE)
        if not f:
            print("Could not open ",out)
            quit(1)
            return
        f.store_string(content)
        f.close()
        print("Notices ",out," ",content.length())
    quit()
