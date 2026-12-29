# 在 Mac 上玩《疾风公路》

本地 2.1 版在 `发行包/世界巡回` 文件夹里。Apple 芯片的 Mac 可以直接打开其中的 `RideHD.app`。Intel Mac 请解压 `RideHD-macOS-x86_64.zip`。

以下链接指向 GitHub 上已发布的版本。从苹果菜单打开「关于本机」。如果「芯片」一项写着 Apple M 系列，下载 [Apple 芯片版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)。如果处理器是 Intel，下载 [Intel 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-x86_64.zip)。

两个版本都需要 macOS 13 或更新版本。解压后打开 `RideHD.app`，选择「街机快赛」或「生涯锦标赛」。第一次进入游戏时，显卡可能需要一些时间编译着色器。

应用采用本地签名，未经 Apple 公证。如果 macOS 提示无法验证开发者，请先确认下载来自 [RideHD 发布页](https://github.com/jingluodreamer/RideHD/releases)。确认信任后，按 [Apple 的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)在「系统设置 → 隐私与安全性」中找到这次打开应用的提示，选择「仍要打开」。

## 操作和进度

用方向键或 WASD 选择，回车确认，Esc 返回。按住 W 加速，A、D 转向，S 刹车，Shift 使用氮气。靠近对手后，J 出拳、空格反手攻击、回车踢腿。按 Esc 暂停或继续。全屏按 F11，部分键盘需要同时按住 Fn。

本地 2.1 版的「街机快赛」共有 26 条路线。选「世界巡回」可以跑东京湾岸、拉斯维加斯大道、阿尔卑斯雪线、摩洛哥红峡和爱琴海风车湾。选「中国巡回」可以跑上海浦江、重庆山城、张家界峰林、敦煌沙海和厦门环岛。「洲际挑战」收录伦敦河桥、迪拜天际线、京都红叶、冰岛极光和里约彩湾。

在「街机快赛 → 比赛形式」选「单人计时」，可以在没有对手、车流和巡警的赛道上练习。重跑时，青色的影子车手会重现个人最佳表现。按 J 或手柄 X 显示或隐藏。单人计时和多车竞速分开记录成绩。

「设置与操作」里的「稳定镜头」和「自动加速」默认关闭。开启稳定镜头后，视角不随压弯侧倾，碰撞时镜头也不会震动。打开自动加速后，按住 S 或手柄 LT 刹车，松开即可恢复加速。

比赛中按 C 切换视角，F3 查看帧率。刷新个人最佳后，重跑时按 G 可以显示或隐藏最佳走线。

「街机快赛 → 经典地区」收录五条重新设计的长赛道。「海岸试骑」保留了 1.0 的 1.2 公里短赛。全部比赛均可离线游玩。详见[赛道和生涯说明](README.md)。

进度保存在 `~/Library/Application Support/RideHD/career.cfg`。如需迁移，先退出游戏，再把该目录下的 `career.cfg` 和 `career.cfg.bak` 复制到另一台 Mac 的同一位置。

## 从源码构建

安装 Xcode 命令行工具、Godot 4.8 标准版和 macOS 导出模板。在仓库根目录按目标芯片选择一条命令。输出位置需要是尚不存在的路径。

```sh
sh mac/build.sh --hd ../RideHD.app arm64
sh mac/build.sh --hd ../RideHD-Intel.app x86_64
```

脚本会从独立的 Godot 工程导出游戏包，添加对应架构的运行程序和许可文件，完成本地签名并验证。可通过环境变量 `GODOT` 指定编辑器可执行文件，通过 `GODOT_MAC_TEMPLATE` 指定模板压缩包。
