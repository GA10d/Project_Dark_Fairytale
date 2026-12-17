# 音频资源说明（全部离线合成）

本目录下所有声音均由 `tools/audio/make_audio.py`（numpy + scipy，无任何外部素材）程序化合成，结果可复现（固定随机种子）。

重新生成（在 `Game/godot` 目录下）：

```
python tools/audio/make_audio.py
```

约 1 分钟（多进程），结束时打印校验表（长度、NaN、峰值、循环接缝、和弦一致性），全部 PASS 才算成功。
源码：`dsp.py`（DSP 工具：ADSR、polyBLEP 振荡器、FM 钟、Karplus-Strong、共振峰滤波、混响、限幅等）、`music.py`（配乐与 stinger）、`sfx.py`（音效）。

格式：WAV，44100 Hz，16-bit PCM，立体声（`intent_tick` 为单声道）。

---

## 一、音乐系统约定（代码依赖，勿改）

| 参数 | 值 |
|---|---|
| 速度 | 90 BPM，4/4 |
| 每拍采样数 | 29,400 |
| 每小节采样数 | 117,600 |
| 循环长度 | 16 小节 = **1,881,600 采样**（42.667 s） |
| 调性 | D 小调（A 和弦处用和声小调 C#） |
| 和弦进行（每小节一个） | Dm – Bb – Gm – A – Dm – F – C – A – Bb – C – Dm – Gm – Bb – Gm – Asus4 – A |

- 所有 loop stem 长度完全相同，必须**同时、采样对齐**播放，只通过音量淡入淡出控制层次。
- 循环已做尾音回卷（混响/余音从结尾叠加回开头），接缝无爆音，可直接无缝循环（Godot 导入设置：Loop Mode = Forward，loop_begin = 0，loop_end = 1881600）。推荐用 `AudioStreamSynchronized` 承载全部 10 个 stem。
- 各 stem 已大致响度对齐（RMS ≈ −20 dBFS，峰值 ≤ −1 dBFS）。全部 10 层同时满音量叠加约 −10 dBFS RMS，所以**音乐总线建议 −6~−9 dB**，或在层数多时降低各层。
- 拍点网格：`beat_index = floor(播放采样位置 / 29400)`；英雄层与 stinger 都应在“下一拍”触发。

## 二、循环层（music/）

| 文件 | 角色 | 内容 | 音域 |
|---|---|---|---|
| `m_lullaby.wav` | calm | 八音盒/钢片琴摇篮曲旋律（非谐波钟形泛音、快衰减、双声部微失谐 → 略带诡异），偶尔有三/六度和声回声 | D5–F6（高） |
| `m_pad.wav` | calm | 温暖阴暗的弦乐 + “ooh/aah”合唱垫，慢起音，宽立体声，大厅混响；含大提琴根音 | D2–A4 |
| `m_pulse.wav` | tension | 低沉心跳（第 1、3 拍 lub-dub）+ 轻微的钟表滴答（tick/tock 左右交替）+ 极低的噪声底鸣 | 低频 + 高频点状 |
| `m_bass.wav` | drive | 跟和弦的 8 分音符低音持续音型（锯齿合成贝斯/低音弦），每 4 小节末有走句 | A1–A3 |
| `m_strings.wav` | tension_high | 紧张高音弦乐：32 分震音和弦 + 每小节后半的断奏琶音，第 4 小节 16 分上行；最后 4 小节加入逐小节升高的高音持续线 | D4–D7 |
| `m_drums.wav` | climax | 太鼓/通鼓律动 + 手鼓 16 分，4 小节一次加花；第 8、16 小节末镲片逆向渐强，落在下一乐句的强拍上 | 打击乐 |

### 英雄层（各自乐器 + 可辨认动机，中音区，留出空间）

| 文件 | 英雄 | 乐器与动机 |
|---|---|---|
| `h_fire.wav` | fire01 | **唢呐**：亮、鼻音重的双簧音色（奇/偶次谐波 + 1.2k/2.6k 共振峰），宽颤音（延迟起振）、滑音上挑、颤音装饰、句尾下滑。狂野英雄式号召动机，后半程升高音区。G4–F6 |
| `h_poison.wav` | poison01 | **低音单簧管/巴松**：带气声的半音滑行线条，诡秘、狡猾。A2–B3 |
| `h_water.wav` | water01 | **竖琴**（Karplus-Strong 拨弦）：三连音流动琶音 + 每小节根音。D2–A5 |
| `h_elec.wav` | elec01 | **失真电吉他/模拟合成器**：16 分切分琶音（3-3-2 重音，重音带五度强力和弦），bitcrush + 嘶嘶电流声，每第 4 小节上行 riff。Bb2–A4（riff 可到 A6） |

### 建议的混音分层（intensity）

| 强度 | 开启的层 | 备注 |
|---|---|---|
| 0 平静/规划 | lullaby 0 dB，pad 0 dB | 其他全部 −80 dB（静音但保持播放） |
| 1 紧张（敌人出现） | + pulse | lullaby −3 dB |
| 2 战斗 | + bass，+ strings | lullaby −8 dB 或淡出，pad −2 dB |
| 3 高潮（Boss/濒危/变身后） | + drums | pad −4 dB |

- 层的淡入淡出时长建议 1–2 小节（1.3–2.7 s）；淡出比淡入慢。
- 英雄层：该英雄行动时在**下一拍**淡入（约 0.3 s 内到 −3 dB），最后一次行动后保持 2–4 小节，再用 1 小节淡出。同时开启的英雄层建议不超过 2 个。
- 已用 `_preview_full_mix.wav`（全部层叠加并限幅）验证全部层同时播放仍协和（每小节色度分析：主要音级 96% 落在和弦内）。

试听：`_preview_full_mix.wav`（全部 10 层）、`_preview_calm_mix.wav`（lullaby + pad）。这两个文件仅供试听，游戏中不需要加载。

## 三、Stinger（一次性，music/）

都从采样 0 开始就是“强拍”，请在拍点上触发；同为 D 小调。播放时建议把音乐总线压低 3–6 dB（变身压低 8 dB）。

| 文件 | 时长 | 内容 |
|---|---|---|
| `st_fire_transform.wav` | 5.0 s | 变身高光：唢呐从 A4 一路滑升到 D6 长音（宽颤音 + 颤音装饰 + 尾部下滑）、太鼓加速连击、开头镲 + 第 3 拍锣与镲、低频轰鸣、弦乐震音铺底 |
| `st_heavy_hit.wav` | 3.0 s | 一记巨大的太鼓 + 低频轰鸣 + 唢呐短促重音（上挑后下滑） |
| `st_poison.wav` | 3.0 s | 巴松/单簧管半音下行 D3→A2 + 气泡 |
| `st_water.wav` | 3.5 s | 竖琴 Dm 上行刮奏 + 八音盒闪光 |
| `st_elec.wav` | 2.5 s | 失真合成器 32 分急速琶音 + D 强力和弦 + 电火花 |
| `st_player_turn.wav` | 3.0 s | 柔和的八音盒短句（A5–D6–E6–F6–D6） |
| `st_enemy_turn.wav` | 4.0 s | 低音铜管式渐强（滤波逐渐打开）+ 定音鼓滚奏 → 第 3 拍重击 |
| `st_victory.wav` | 7.5 s | Bb – C – D 大三和弦（皮卡迪三度，苦乐参半的解决）：弦乐 + 合唱 + 竖琴 + 八音盒旋律 + 轻锣 |
| `st_defeat.wav` | 5.0 s | 八音盒下行，越来越慢、音高逐渐下沉（发条耗尽），最后“咔嗒”停止；低音弦乐 Dm 淡出 |
| `st_level_start.wav` | 4.0 s | 标题卡重击（太鼓 + 轰鸣 + 镲 + Dm 弦乐短奏）+ 钢片琴上行琶音 |

## 四、音效（sfx/）

全部峰值归一到 −1 dBFS（引擎里请按类别设置音量：UI 建议 −12 dB，脚步 −8 dB，其余按需要）。`fire_loop`、`storm_loop` 为 4.0 s 无缝循环（导入时开启 Loop）。

| 文件 | 说明 |
|---|---|
| `ui_click` | 清脆短点击（木质点 + 高频短音） |
| `ui_hover` | 极轻的上滑小音 |
| `ui_confirm` | 八音盒两音上行 A5→D6 + 钢片琴高音 |
| `ui_cancel` | 八音盒两音下行，更暗 |
| `ui_deny` | 低沉嗡嗡两声“不行” |
| `intent_tick` | 敌人意图提示用的小钟表滴答（单声道） |
| `step_light` / `step_heavy` | 轻脚步（木地板闷响）/ 重脚步（低频冲击 + 地板吱嘎） |
| `whoosh` | 挥动破风声（带声像移动） |
| `hit_light` | 轻击：瞬态 + 中频冲击 |
| `hit_heavy` | 重击：瞬态 + 低频重击 + 破裂声 + 小房间混响 |
| `push_collide` | 推撞闷响 + 小物件哗啦 |
| `death` | 黑暗消散：多层耳语 + 下沉低音 + 碎粒逐渐散去 |
| `spawn` | 大地隆隆 + 木头吱嘎 + 碎屑 |
| `heartbeat` | 单次心跳 lub-dub |
| `fire_ignite` | 擦火 + 呼地燃起 + 开始噼啪 |
| `fire_loop` | 4 s 无缝火焰燃烧循环（低吼 + 噼啪） |
| `fire_burst` | 大型“轰”的火焰爆燃 |
| `explosion` | 深沉爆炸 + 碎裂 + 碎片散落 |
| `burn_tick` | 持续灼烧伤害的嘶嘶 + 噼啪 |
| `water_splash` | 水花 + 水滴 |
| `water_wave` | 浪涌冲刷（立体声） |
| `water_slap` | 湿漉漉的拍击 |
| `water_bubble` | 清亮气泡串 |
| `poison_bubble` | 低沉黏稠的毒液咕嘟 |
| `poison_gas` | 毒气嘶嘶喷出 |
| `poison_burst` | 湿爆 + 飞溅 + 嘶嘶尾音 |
| `whisper` | 诡异多层耳语（毒系普攻） |
| `zap` | 短促电击 |
| `zap_chain` | 噼啪连锁闪电 |
| `thunder` | 雷声：炸裂 + 长滚雷（约 5.8 s） |
| `storm_loop` | 4 s 无缝雨声 + 远雷隆隆循环 |
| `shield` | 护盾：FM 钟和弦 + 嗡鸣 + 高频闪光 |
| `teleport` | 传送：上下扫频 + 闪烁 + 风声 |
| `lantern_smash` | 灯笼砸碎：玻璃碎裂 + 金属叮当 |
| `chrysalis_form` | 蛹形成：约 3 s 逐渐升高的闪烁持续音 |
| `chrysalis_crack` | 蛹开裂：脆响 + 吱嘎 + 细碎玻璃 |
| `chrysalis_burst` | 蛹破裂：玻璃大碎裂 + 低频轰鸣（约 2 s 主体） |
| `wings_unfurl` | 展翅：巨大的风声 + 火焰咆哮（约 2 s 主体） |
| `flash_impact` | 黑白闪帧用的极短重“砰” |
| `crawler_bite` | 爬虫撕咬：两下咔嚓 + 嘎吱 |
| `spit` | 湿漉漉的吐射 |
| `roll` | 滚动隆隆（约 1 s，声像左→右） |
| `lamp_throw` | 抛灯：风声 + 玻璃余韵 |
| `globe_hit` / `globe_crack` / `globe_shatter` | 玻璃球：敲击 / 开裂 / 粉碎 |
| `heal` | 回血：八音盒上行三音 + 亮闪 |
| `frost_hit` / `freeze` / `thaw` / `ice_slide` | 霜：冰晶碎裂 / 结冰噼啪 + 上升泛音 / 融化滴水 / 冰面刮擦 |
| `wax_splat` / `wax_harden` | 蜡：黏稠落地 / 凝固的咔（定身） |
| `grass_rustle` / `vine_whip` / `grow` | 草：叶子沙沙 / 藤蔓抽打 / 发芽上行 |
| `wind_gust` / `pinwheel` | 风：阵风（全场风、风攻）/ 纸风车哗啦旋转 |
| `bubble_pop` / `bubble_trap` | 泡泡：一串啵 / 困泡的嗡 |
| `train_chug` | 铁皮小火车：两声 choo-choo + 铁轨咔嗒 |
| `oil_splat` / `steam_hiss` | 油泼洒 / 蒸汽嘶 |
| `ui_page` / `tip_chime` | 翻页（帮助、制作人员）/ 提示卡出现的两声钢片琴 |
| `tooth_tink` / `floor_crack` | 牙仙：小牙齿的"叮" + 小硬币（敲牙、枕头下、撬地板）/ 木地板吱嘎断裂 + 闷响（踩塌、塌陷、新的裂地板） |
| `needle_stitch` / `cotton_burst` | 缝线布偶：针扎布 + 拉线的嗖（拉线头、缝补、线连、替身、傀儡）/ 替身炸开的闷"噗" + 棉絮沙沙（爆棉） |

新加的音效排在 `sfx.SFX` 列表最后，前面音效的随机种子（5000 + 序号）不变；只重渲新音效可以不动旧文件（策划案 23 §8 D）。

## 五、manifest.json

记录 bpm、拍号、小节数、循环采样数、采样率、调性、16 小节和弦进行、各循环层角色（hero 层附带英雄 id：fire01 / poison01 / water01 / elec01）、stinger 与 sfx 列表，供游戏代码读取。

## 六、已知局限

- 全部为程序合成，唢呐/单簧管/竖琴等是“风格化近似”，不是采样级真实乐器；后续可用真实录音替换同名文件，只要保持上述长度与调性约定。
- 若修改脚本后重新生成，校验表中 `seam` 列为“接缝跳变/典型跳变 倍数 / 接缝高频能量相对其他小节线”，两者分别需 ≤1 与 <2。

## 七、每个地方的曲子（策划案 33）

上面一到五节是**儿童房的原配乐**。其余地方各有一首自己的曲子，放在 `music/<曲名>/<分轨>.ogg`，由 `tools/audio/make_themes.py` 生成（曲子定义在 `tools/audio/themes.py`）：

```
python tools/audio/make_themes.py               # 全部，约 4 分钟（4 核）
python tools/audio/make_themes.py kitchen boss  # 只重渲这几首
python tools/audio/make_themes.py --preview     # 另写 tools/audio/_previews/ 下的试听混音（不进仓库）
```

- 约定和原配乐一样：每首 16 小节、所有分轨等长同步、只调音量；但每首有自己的 BPM 和调（`themes.json` 里的 `bpm`、`shift` = 离 D 几个半音，stinger 按它升降调）。
- 分轨按角色命名：战斗曲 `lead pad pulse bass high drums h_fire h_poison h_water h_elec`；安静曲（标题、安全屋、走廊）`lead pad color`。原配乐的文件在 `themes.json` 里按同样的角色列出。
- 哪里放哪首、每级强度各层多响：`data/music.json`。
- 格式 Ogg Vorbis q3（约 112 kbps）。Godot 里 Ogg 循环是采样级无缝的（实测和 WAV 一样）。
- 校验：长度 = 16 小节、峰值不过 0 dBFS、循环接缝（跳变 ≤ 1.5 倍典型跳变，接缝高频 < 其他小节线 3 倍）。
- 故障房（`glitch`）多一条 `glitch` 分轨，而且所有分轨按 `themes.py` 的 `GLITCH_PLAN` 做同一套故障剪辑（策划案 33 §3.1）。
