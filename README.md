# CS2 加载慢，修到从 83 秒变成 7 秒

![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?logo=powershell&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)
![Status](https://img.shields.io/badge/Status-active-brightgreen)
![CI](https://github.com/Aobaxi/cs2-load-fix/actions/workflows/ci.yml/badge.svg)

去年冬天我的 CS2 进一张图要一分半。不是网络的事，地图数据早就在本地，是打开地图之后那段没人看得见的时间。

这篇记的是后来怎么弄的，四个脚本 + 一个测速器，全在 `scripts/` 里。

## 先看现象

我翻的是游戏自己写的日志：`...\Counter-Strike Global Offensive\game\csgo\pwa_<steamid>_<date>.log`。

里面有 `[Client] Map: "de_dust2"` 这行，还有一行 `CGameClientConnectPrerequisite connection succeeded`。两个时间戳一减，就是这张图真正加载了多久。

11 月 16 日 00:43 那次，de_dust2 **83 秒**。

同一个日志里还有一句更烦的：

```
[RenderSystem] Video config version number changed
( 'cfg\cs2_video.txt' is version 16, current version is 17 ). Resetting video config.
```

意思是游戏把视频配置重置了。刷新率、垂直同步、MSAA 全回默认，改完下次进游戏又变回去。

## 我改了什么

四件，一次全上了——所以老实说，我没法告诉你是哪一件救了命，可能是几件一起。

**一、让杀毒软件别进去扫。** `scripts/defender-exclusions.ps1`

把 Steam 库、Steam 自己、竞技平台目录加进排除列表，再把 `cs2.exe`、`steam.exe`、`steamwebhelper.exe` 也按进程排除。每次开机第一张图都要读几百兆文件，实时扫描盯着这些读写，慢是必然的。

脚本会自己从注册表找 Steam 装在哪，不用改路径：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\defender-exclusions.ps1
```

要看加了什么、可以写 `-List`；反悔就 `-Remove`。

**二、电源计划别省电。** `scripts/power-plan.ps1`

原来跑的是平衡模式，CPU 一直踩在低频上。改成高性能，最小处理器状态也拉满：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\power-plan.ps1
```

笔记本上这么干会很烫、续航会掉，脚本里留了 `-MinState` 参数，可以只调到 50。

**三、视频配置等游戏退出了再改。** `scripts/patch-video-config.ps1`

这条有点绕。游戏在跑的时候改 `cs2_video.txt`，退出就被它覆盖回去。所以脚本是等——盯着 `cs2` 进程，连续 15 秒看不到它，才动手。

改三样：刷新率 165 → 144（165 是我那台显示器的默认，游戏里实际带不动稳定）、垂直同步关掉、MSAA 8x → 4x。

```powershell
powershell -ExecutionPolicy Bypass -File scripts\patch-video-config.ps1 -Hz 144 -Msaa 4
```

改之前会存一份 `.whale-bak`，想退回去就改名回去。

**四、别让 Steam 以管理员身份跑。** `scripts/steam-noadmin.ps1`

之前为了别的事给 `steam.exe` 勾过「以管理员身份运行」，那个设置一直留在注册表的兼容性标记里（`AppCompatFlags\Layers`，值 `~ RUNASADMIN`）。Steam 提权跑，CS2 也跟着提权，之后输入法、录屏、覆盖层都容易出问题。

这个脚本要管理员权限——因为杀掉 Steam 需要。它会删掉那个注册表值，然后用 explorer 以普通用户身份把 Steam 重新拉起来。

> 注意：在我机器上这一步**没成**，日志里是 `steam NOT running after relaunch`。注册表值删掉了，但 explorer 那下没把 Steam 叫起来，最后是我自己点开的。如果你也遇到，手动开一次就行，注册表那边已经是干净的了。

## 之后怎么确认有用

`scripts/watch-load.ps1` 挂在后台，等你下一次开游戏，退出来之后解析最新那份 pwa 日志，把每张图的加载秒数打出来：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\watch-load.ps1
```

次日 01:11 那次，同样是 de_dust2：**7 秒**。

```
map=de_dust2     load_sec=83   at=00:43:21
map=de_dust2     load_sec=7    at=01:11:39
map=de_vertigo   load_sec=9    at=00:45:17
map=aim_botz     load_sec=5    at=00:47:38
```

veritgo 9 秒、练枪图 5 秒，都在合理范围，只有第一张图 83 秒——这也说明问题是「开机后第一次读盘」，不是地图本身大。

## 几句实话

- **没有对照组。** 四件事一起做的，没有一次只改一样再测。要严谨得从头来一遍，我没那个耐心。
- **83 → 7 只测了一次。** 一次一个样本，说服力有限。之后几天体感一直是这个速度，但没有系统记录。要是我重做，会让 `watch-load.ps1` 常驻，攒三十次再说。
- 那 83 秒里的 11 月 16 号刚好是视频配置被重置的那次（version 16 → 17）。重置会不会**本身**就拖慢首图加载，我没有证据，只能说是巧合得有点巧。
- 脚本只在我这一台机器上跑过：Windows 10、Steam 装在 E 盘、游戏走完美世界竞技平台启动。别的环境路径要自己看日志。

## License

MIT
