# 天亮以前 · Before the Light — Godot 项目

（仓库名 Project_Dark_Fairytale 是定名前的工作名。）

当前运行血月美术版。制作与替换说明见 [美术交付](../../Art/README.md)，运行资源见 [房间与元素](night/README.md)。下方模型和图标命令对应初版白模工具。

双击 `运行Demo.bat` 开始，或用 Godot 4.8 打开本目录后按 F5。

## 打 Windows 包（不用装 Godot 就能玩）

预设在 `export_presets.cfg`（Windows x64，pck 嵌进 exe）。导出模板用 Godot 4.8 官方的 `windows_release_x86_64.exe`，放在 `Art/cache/`（不进 git）：

```
godot --headless --path Game/godot --import
godot --headless --path Game/godot --export-release "Windows x64" ../dist/BeforeTheLight.exe
```

- 游戏运行时用 FileAccess 直接读的文件（所有 `*.json`、`assets/icons/*.svg`）靠 `include_filter` 打进包；新加这类文件时检查一下过滤规则。
- 存档在 `%APPDATA%\BeforeTheLight`。
- 包里的 exe 放在仓库 `Game/dist/` 下运行时，会优先读 `工具/` 里的技能和元素数据（和开发时一样）；放在别处时读包里的 `data/` 副本。

完整说明（操作、三关、界面、演出、音乐、代码结构、自测命令）见 `../../策划案/09_Godot_Demo实现.md`。

- 技能数值读 `../../工具/怪物技能配置/data/技能配置.json`，改完重开游戏就生效。
- 模型：`tools/blender/build_models.py`（说明见 `assets/models/README.md`）。
- 音乐和音效：`tools/audio/make_audio.py`（说明见 `assets/audio/README.md`）。
- 图标：`tools/icons/make_icons.py`。
