# 疾风公路 · RideHD 2.0

**[下载 Windows x64 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-Windows-x64.zip)　·　[下载 Apple 芯片 Mac 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)　·　[下载 Intel Mac 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-x86_64.zip)**

单人 3D 摩托竞速游戏，中文界面。解压就能离线跑完 30 场生涯比赛，也可以直接在街机模式里选车、选赛道。无需原版游戏数据、启动器或 Godot 编辑器。

![太平洋公路实机画面，车手在海边弯道与对手并排竞速](docs/images/coast.png)

## 启动游戏

| 系统 | 解压后打开 |
| --- | --- |
| Windows 10 / 11，64 位 | 打开 `RideHD` 文件夹，双击 `RideHD.exe`。请把 `RideHD.pck` 留在同一目录。 |
| macOS 13 及以上 | 在「关于本机」确认芯片类型，下载对应版本，解压后打开 `RideHD.app`。两个 Mac 包均使用本地签名，未经 Apple 公证。[Mac 版说明](在Mac上运行.md) |

首次启动可能需要等待显卡编译着色器。画面卡顿时，可在「设置与操作」中选择「流畅」并关闭动态模糊。

## 找到想跑的赛道

从「街机快赛」进入下列任一组。六辆车和所有路线从第一场就可选。选中「难度」后按左右方向键切换组别。

| 入口 | 路线 | 新秀组里程 |
| --- | --- | --- |
| 全新赛道 | 霓港大道、冷杉垭口、晴湾小镇、金穗丘陵、潮汐长滩 | 2.10 至 3.40 公里 |
| 经典地区 | 城市、内华达山脉、半岛、纳帕谷、太平洋公路 | 4.10 至 5.60 公里 |
| 海岸试骑 | RideHD 1.0 的海岸短赛，六车同场，固定新秀难度 | 1.20 公里 |

「经典地区」沿用旧版的五个地区名称和高清场景，弯道、坡度和里程均重新设计。下载包不含商业原版地图、音乐或过场。

![街机快赛的经典地区选单，五条路线都可直接选择](docs/images/regions.png)

## 生涯与车库

在「生涯锦标赛」从新秀组出发，依次挑战精英组和大师组。每组有十场比赛，每场进入前三名即可晋级。第一次晋级有额外奖金，命中对手和甩开巡警也能增加完赛奖金。被捕会扣除罚款。

到「车库」选购六辆摩托车，换上八种涂装之一，或升级发动机、轮胎和护甲。每个零件有三级，升级会保留在对应车辆上。街机模式单独记录最佳用时，不影响生涯余额。

![车库内可以选车、升级零件和更换涂装](docs/images/shop.png)

游戏自动保存进度、车库和设置。Windows 存档在 `%APPDATA%\RideHD\career.cfg`，Mac 存档在 `~/Library/Application Support/RideHD/career.cfg`。上一次存档保存在旁边的 `career.cfg.bak`。2.0 使用独立存档，不会覆盖 1.0 的生涯。

## 操作

![疾风公路主菜单，提供街机快赛、生涯锦标赛、车库和设置](docs/images/home.png)

| 操作 | 按键 |
| --- | --- |
| 选择、确认、返回 | 方向键或 WASD 选择，回车确认，Esc 返回。鼠标左键选择，右键返回 |
| 加速、刹车 | W / ↑ 加速，S / ↓ 刹车 |
| 左右转向 | A、D 或 ←、→ |
| 氮气加速 | 加速时按住 Shift，松开后逐渐恢复 |
| 近身格斗 | 靠近对手后按 J 或 Insert 出拳，空格反手攻击，回车踢腿 |
| 暂停、继续 | Esc。暂停后可重来，或按退格键退出本场 |
| 全屏 | F11 |

弯道上冲出白线会掉速。撞车可能损伤车况，摔倒后会自动扶车。巡警接近时，尽量保留氮气拉开距离。

## 从源码运行与打包

用 Godot 4.8 标准版打开 [godot/project.godot](godot/project.godot)，按 F5 即可运行独立版。打包前安装同版本的目标平台导出模板。以下命令在仓库根目录执行。

Windows x64 需要 Python 3.11 或更高版本。可将 `--godot` 后的值换成编辑器路径。

```powershell
python scripts/package_windows_hd.py RideHD-Windows-x64.zip --godot godot
```

在 Mac 上安装 Xcode 命令行工具。脚本默认使用 Apple 芯片模板，最后一个参数也可设为 `x86_64`。详见[构建步骤](在Mac上运行.md)。

```sh
sh mac/build.sh --hd ../RideHD.app arm64
```

在 macOS 或 Linux 上可以用以下命令运行比赛逻辑、存档和车库测试。

```sh
godot --headless --path godot --script "$PWD/tests/standalone.gd"
```

## 项目与许可

RideHD 2.0 在 1.0 高清渲染器的基础上加入独立比赛系统。历史版所用的 [rr95](https://github.com/xzyxzy/rr95) 移植代码和构建资料仍保留在仓库中，独立版只需要 Godot 工程。需要旧版外接数据功能的玩家可以下载 [RideHD 1.0.0](https://github.com/jingluodreamer/RideHD/releases/tag/v1.0.0)。

项目代码沿用 [AGPL-3.0](LICENSE)。原移植由 [xzy](https://github.com/xzyxzy) 和 [peemosa](https://github.com/peemosa) 等人开发，源自 [rr95decomp](https://github.com/xzyxzy/rr95decomp)。Road Rash 是 Electronic Arts 的商标，本项目与 Electronic Arts 无隶属关系。

- [Godot](mac/GODOT_LICENSE.txt) 和[第三方声明](mac/GODOT_COPYRIGHT.txt)、[SDL](mac/SDL-LICENSE.txt)、[Independent JPEG Group](src/game/jpeg/README)、[dr_mp3](third_party/dr_mp3/LICENSE.txt)、[Liberation 字体](assets/rr95data/FONTS/LICENSE-Liberation.txt)。
- 道路、地形与天空使用 Poly Haven 的 [Asphalt 02](https://polyhaven.com/a/asphalt_02)、[Rocky Terrain 02](https://polyhaven.com/a/rocky_terrain_02)、[Withered Grass](https://polyhaven.com/a/withered_grass)、[Concrete Pavement](https://polyhaven.com/a/concrete_pavement)、[Cliff Side](https://polyhaven.com/a/cliff_side) 和 [Kloppenheim 06 Pure Sky](https://polyhaven.com/a/kloppenheim_06_puresky)，采用 [CC0](https://polyhaven.com/license)。
- 中文备用字体 Ride Sans 由 [Noto Sans SC](https://github.com/google/fonts/tree/main/ofl/notosanssc) 提取界面所需字符并固定字重，采用 [SIL Open Font License 1.1](godot/fonts/OFL.txt)。
