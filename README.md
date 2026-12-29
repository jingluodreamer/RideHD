# 暴力摩托高清版 · RideHD

**[下载 Windows 64 位版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-Windows-x64.zip)　·　[下载 Mac 版（Apple 芯片）](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)　·　[所有版本](https://github.com/jingluodreamer/RideHD/releases)**

打开游戏，按回车进入「海岸试骑」。你从第六位发车，沿海岸公路跑完 1.2 公里。出弯时尽量留在白线内，冲到路肩上会掉速。这个模式可以直接玩，无需原版文件或 Godot 编辑器。

![海岸试骑实机画面，车手在海边公路上压弯超车](docs/images/coast.png)

## 启动游戏

| 系统 | 解压后打开 |
| --- | --- |
| Windows 10 1903 及以上或 Windows 11，x64 | 进入 `RideHD` 文件夹，双击 `RideHD.exe`。请把其他文件留在同一目录。 |
| macOS 13 及以上，Apple 芯片 | 打开 `RideHD.app`。应用使用本地签名，未经 Apple 公证。 |

首次进入游戏时，显卡可能需要一些时间编译着色器。

| 操作 | 按键 |
| --- | --- |
| 选择、确认 | 方向键或 WASD 选择，回车确认 |
| 加速、刹车 | W 或 ↑ 加速，S 或 ↓ 刹车 |
| 左右转向 | A、D 或 ←、→ |
| 出拳、反手攻击、踢腿 | J 或 Insert 出拳，空格反手攻击，回车踢腿 |
| 暂停、继续 | Esc |
| 退出本场 | 暂停后按退格键 |
| 试骑结束 | 回车再跑一场，Esc 返回主菜单 |
| 全屏切换 | F11 |
| 退出游戏 | Windows 按 Alt+F4，Mac 按 ⌘ Q |

![主菜单提供海岸试骑、完整游戏和退出游戏三个入口](docs/images/home.png)

<a id="play"></a>
## 使用自己的原版文件

「完整游戏」通过 [rr95](https://github.com/xzyxzy/rr95) 运行街机、生涯、车行和存档等功能。下载包不含原版游戏数据、原声、过场或第三方汉化包。

1. 准备自己的 PC 版 Road Rash 游戏目录。上游支持 Windows 95 光盘版和 Windows 30 周年版。
2. 在主菜单选择「完整游戏」，选中包含 `DATA`、`IMAGES`、`AUDIO` 和 `TEXT` 的上级文件夹。需要过场时请保留 `VIDEO` 文件夹。
3. 下次选择「完整游戏」时会沿用上次的目录。要更换目录，在启动菜单按 F2。

高清界面的标题和提示使用中文。完整模式的部分菜单、对话和车手名称使用本机游戏文件中的语言。

生涯模式请到「休息室」保存进度。Windows 存档位于「文档」下的 `rr95-fork\saves`，Mac 存档位于 `~/Library/Application Support/rr95-fork/saves/`。生涯中途退赛会扣除维修费，余额不足时会重置当前角色的生涯。

## 从源码运行

用 Godot 4.8 标准版导入 [godot/project.godot](godot/project.godot)，按 F5 即可试骑。完整游戏还需要编译 rr95。开发时可用环境变量 `RR95_CORE` 指定比赛程序，用 `RR95_DATA` 指定自己的游戏目录。

### Windows x64

安装 Python 3.11 或更高版本、Godot 4.8 标准版及配套的 Windows 导出模板。将 Godot 编辑器加入 PATH，或用 `--godot` 传入编辑器路径。在仓库根目录打开 PowerShell。

```powershell
python scripts/setup_tools.py --arch x64
python scripts/build.py --arch x64 --config Release --target rr95
python scripts/package_windows_hd.py RideHD-Windows-x64.zip --godot godot
```

### Apple 芯片 Mac

安装 Xcode 命令行工具、Python 3.11 或更高版本、CMake 3.24 或更高版本、Ninja、Godot 4.8 标准版和配套的 macOS 导出模板。

```sh
sh mac/build.sh --hd - ../RideHD.app
```

这里的 `-` 表示只打包程序和试骑资源。[Mac 构建说明](在Mac上运行.md) 介绍了本地游戏目录和可选画面增强。

## 源码与许可

RideHD 是基于 [rr95](https://github.com/xzyxzy/rr95) 的非官方社区项目。原移植由 [xzy](https://github.com/xzyxzy) 和 [peemosa](https://github.com/peemosa) 等人开发，游戏程序源自 [rr95decomp](https://github.com/xzyxzy/rr95decomp)。Road Rash 是 Electronic Arts 的商标。本项目与 Electronic Arts 无隶属关系，也未获其背书。

2026 年 12 月 29 日发布的分支增加了 Godot 3D 场景、高清骑手与车辆、中文界面、海岸试骑，以及 Windows x64 和 Apple 芯片 Mac 的适配。项目代码沿用 [AGPL-3.0](LICENSE)。第三方组件及资源保留各自的许可。

- [Godot](mac/GODOT_LICENSE.txt) 和[第三方声明](mac/GODOT_COPYRIGHT.txt)、[SDL](mac/SDL-LICENSE.txt)、[Independent JPEG Group](src/game/jpeg/README)、[dr_mp3](third_party/dr_mp3/LICENSE.txt)、[Liberation 字体](assets/rr95data/FONTS/LICENSE-Liberation.txt)。
- 道路、地形与天空使用 Poly Haven 的 [Asphalt 02](https://polyhaven.com/a/asphalt_02)、[Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02)、[Withered Grass](https://polyhaven.com/a/withered_grass)、[Concrete Pavement](https://polyhaven.com/a/concrete_pavement)、[Cliff Side](https://polyhaven.com/a/cliff_side) 和 [Kloppenheim 06 Pure Sky](https://polyhaven.com/a/kloppenheim_06_puresky)，采用 [CC0](https://polyhaven.com/license)。
- Mac 过场增强使用 [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0) 的模型，见[许可](mac/film/Real-ESRGAN-LICENSE.txt)和[转换脚本](mac/film/convert.py)。Windows 版使用显卡着色器增强过场。
