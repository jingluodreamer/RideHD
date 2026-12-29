# 在 Mac 上运行暴力摩托高清版

## 启动游戏

下载 [Mac 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)，解压后打开 RideHD.app。选择「海岸试骑」即可开始。要进入「完整游戏」，请选中自己的 PC 版 Road Rash 游戏目录。

高清版面向装有 macOS 13 或更高版本的 Apple 芯片 Mac。首次启动或移动应用后，Metal 可能需要一段时间编译着色器。游戏运行时无需另开 Godot 编辑器。

| 操作 | 默认按键 |
| --- | --- |
| 高清菜单选择、确认 | WASD 或方向键选择，回车确认 |
| 跳过过场 | 回车 |
| 加速、刹车 | W 或 ↑ 加速，S 或 ↓ 刹车 |
| 左右转向 | A、D 或 ←、→ |
| 低速下车 | Shift+D |
| 正手攻击 | Insert 或 J |
| 反手攻击 | 空格，可按住蓄力后松开 |
| 踢腿 | 回车 |
| 摔车后移动 | W、S 控制前后，A、D 控制左右，也可用方向键。松开方向键和 WASD 后自动跑回摩托车 |
| 暂停、继续 | Esc |
| 退出本场 | 暂停后按退格键 ⌫ |
| 切换仪表 | F10 |
| 切换全屏 | F11 或 ⌘ F |
| 退出游戏 | ⌘ Q |

可在「休息室 → 控制设置」改键。高清版优先使用自定义按键。方向键和 Insert 仍按默认设置使用时，未分配给其他动作的 WASD 和 J 也可使用。输入名字时可以正常输入字母。Mac 键盘把功能键用于系统操作时，请同时按住 Fn。

## 完整游戏的画面与存档

Godot 负责 3D 赛道、摩托车、人物动作、比赛仪表和车行展厅。随应用启动的 rr95 程序负责比赛规则、对手、碰撞、原声和存档。部分选项页、存读档界面和俱乐部对话保留原版插画及布局。

高速摔车时，车手会翻滚、滑行，再撑地起身。警察抓到车手时，画面会出现「你被捕了」和上铐动作。即使关闭过场短片，这段动作也会保留。生涯罚款和结算仍由原程序处理。

「休息室 → 选项 → 显示」可调整画质、全屏、动态模糊、过场增强和帧率上限。默认画质为「均衡」。高分屏上想保留更多细节可选「超清」，帧率不稳时可选「流畅」。动态模糊只在高速骑行时作用于经过的景物。车辆挡住骑手时会暂时淡出，碰撞判定照常生效。

过场增强在本机将常规过场从 320×192 放大到 1280×768，车行短片从 320×172 放大到 1280×688，沿用原片的帧率和声音。模型未就绪时由着色器放大。若连续四帧处理超时，本段余下画面改用着色器，下一段重新尝试四倍增强。

生涯模式下，当前等级已取得前三名的赛道会显示「已达标」。要保留比赛结果和购车记录，请在休息室选择「保存游戏」或「另存为」。

**生涯模式下，暂停后按退格键退赛也要付维修费。** 费用按当前车价的十分之一取整。余额不足时，游戏会把当前角色的等级、赛道进度、余额和摩托车重置为初始状态。

高清版和经典版共用 `~/Library/Application Support/rr95-fork/` 下的 `rr95.ini`、`saves/` 和 `achievements.ini`。高清版独有的画面选项保存在 `godot/display.cfg`。

## 从源码生成应用

准备 Xcode 命令行工具、Python 3.11 或更高版本、CMake 3.24 或更高版本和 Ninja。在源码根目录执行下列命令。第一个参数传入 `-` 即可构建公开试骑版。若要制作包含自己游戏文件的本地版本，请改用游戏数据目录，需包含 `DATA`、`IMAGES`、`AUDIO`、`TEXT` 和 `VIDEO`。第二个路径是新应用的名称。脚本会保护已存在的应用。

### 构建高清版

使用 [Godot 4.8 标准版](https://godotengine.org/download/macos/) 和对应的 macOS 导出模板。脚本会查找 `~/Applications/Godot.app` 或 `/Applications/Godot.app`，模板默认位于 `~/Library/Application Support/Godot/export_templates/4.8.stable/macos.zip`。安装在其他位置时，可用环境变量 `GODOT` 指定编辑器可执行文件，用 `GODOT_MAC_TEMPLATE` 指定模板压缩包。

```sh
sh mac/build.sh --hd - ../RideHD.app
```

脚本在临时目录导入 `godot/`，导出资源包，组装应用并在本机签名。传入游戏数据目录时，脚本还会从本机人物和休息室的 RRI 文件生成 1280×960 菜单插画。带原版文件的构建仅供本人使用。若要在编辑器中调试，打开 `godot/project.godot`，用 `RR95_CORE` 指定高清应用的 `Contents/MacOS/rr95`，用 `RR95_DATA` 指定包含原版游戏数据的目录。

### 构建经典版

```sh
sh mac/build.sh "../暴力摩托经典版.app/Contents/Resources" "../暴力摩托经典版-Fork-新构建.app"
```

两种构建都会获取并校验 SDL3 和 XZ 源码，使用 macOS 的 liblzma，编译 ARM64 程序并在本机签名。源码仓库不含原版游戏数据。

## 来源和许可

- 社区移植基于 [rr95](https://github.com/xzyxzy/rr95) 的 `linux-patch` 分支，提交 `2dd301b4f39ae46af6740004710275961b21cb8a`，代码采用 AGPLv3，见 [LICENSE](LICENSE)。原游戏数据及汉化内容的权利归各自权利人。
- 2026 年 12 月 27 日的 Mac 适配涵盖文件系统、线程与计时、中文文字绘制、Apple DLS 音源、窗口默认设置和应用打包。经典版默认跳过开场动画，使用经典 AVI 过场。docs 中的英文平台说明来自上游。
- Godot 的许可和第三方声明见 [GODOT_LICENSE.txt](mac/GODOT_LICENSE.txt) 和 [GODOT_COPYRIGHT.txt](mac/GODOT_COPYRIGHT.txt)。
- 道路、地形与天空使用 Poly Haven 的 [Asphalt 02](https://polyhaven.com/a/asphalt_02)、[Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02)、[Withered Grass](https://polyhaven.com/a/withered_grass)、[Concrete Pavement](https://polyhaven.com/a/concrete_pavement)、[Cliff Side](https://polyhaven.com/a/cliff_side) 和 [Kloppenheim 06 Pure Sky](https://polyhaven.com/a/kloppenheim_06_puresky)，采用 [CC0](https://polyhaven.com/license)。
- 本地画面增强使用 [Real-ESRGAN v0.2.5.0](https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0) 的 `realesr-general-x4v3` 和 `realesr-general-wdn-x4v3` 权重，比例为 87% 和 13%。Core ML 模型已包含在 `mac/film/RideFilm.mlpackage`，常规构建无需安装 PyTorch。重建模型时可在两份权重所在目录运行 [convert.py](mac/film/convert.py)，项目许可见 [Real-ESRGAN-LICENSE.txt](mac/film/Real-ESRGAN-LICENSE.txt)。
