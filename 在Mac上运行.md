# 在 Mac 上玩《疾风公路》

从苹果菜单打开「关于本机」。如果「芯片」一项写着 Apple M 系列，下载 [Apple 芯片版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-arm64.zip)。如果处理器是 Intel，下载 [Intel 版](https://github.com/jingluodreamer/RideHD/releases/latest/download/RideHD-macOS-x86_64.zip)。

两个版本都需要 macOS 13 或更新版本。解压后打开 `RideHD.app`，选择「街机快赛」或「生涯锦标赛」。第一次进入游戏时，显卡可能需要一些时间编译着色器。

应用采用本地签名，未经 Apple 公证。如果 macOS 提示无法验证开发者，请先确认下载来自 [RideHD 发布页](https://github.com/jingluodreamer/RideHD/releases)。确认信任后，按 [Apple 的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)在「系统设置 → 隐私与安全性」中找到这次打开应用的提示，选择「仍要打开」。

## 操作和进度

用方向键或 WASD 选择，回车确认，Esc 返回。按住 W 加速，A、D 转向，S 刹车，Shift 使用氮气。靠近对手后，J 出拳、空格反手攻击、回车踢腿。按 Esc 暂停或继续。全屏按 F11，部分键盘需要同时按住 Fn。

「街机快赛 → 经典地区」收录五条重新设计的长赛道。「海岸试骑」保留了 1.0 的 1.2 公里短赛。全部比赛均可离线游玩。详见[赛道和生涯说明](README.md)。

进度保存在 `~/Library/Application Support/RideHD/career.cfg`。如需迁移，先退出游戏，再把该目录下的 `career.cfg` 和 `career.cfg.bak` 复制到另一台 Mac 的同一位置。

## 从源码构建

安装 Xcode 命令行工具、Godot 4.8 标准版和 macOS 导出模板。在仓库根目录按目标芯片选择一条命令。输出位置需要是尚不存在的路径。

```sh
sh mac/build.sh --hd ../RideHD.app arm64
sh mac/build.sh --hd ../RideHD-Intel.app x86_64
```

脚本会从独立的 Godot 工程导出游戏包，添加对应架构的运行程序和许可文件，完成本地签名并验证。可通过环境变量 `GODOT` 指定编辑器可执行文件，通过 `GODOT_MAC_TEMPLATE` 指定模板压缩包。
