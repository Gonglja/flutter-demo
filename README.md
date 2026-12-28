# RV1126B 系统监控

针对 `70cda24084a538fe` 的 Buildroot ARM64 环境。使用 Flutter 3.35.1（Dart 3.9.0）的 `dart:ui` 和 flutter-ci 调试引擎，通过 C Embedder 软件渲染到 `/dev/fb0`。依赖板载思源黑体和 720×1280 XR24 屏幕。

## 环境信息

### 目标设备

| 项目 | 值 |
| --- | --- |
| 设备序列号 | `70cda24084a538fe`（写在 `deploy.ps1` 的 `$serial`） |
| 系统 | Buildroot 2024.02（`VERSION=-g09b0c2b369`，`RK_BUILD_INFO=...rockchip_rv1126b`） |
| 内核 | `Linux rv1126bp-buildroot 6.1.141 #25 SMP Wed Dec 16 06:37:45 UTC 2026 aarch64 GNU/Linux` |
| 显示 | `/dev/fb0`，720×1280，32bpp XR24（内存序 BGRA） |
| DRM 叠加 | `/dev/dri/card0`，CRTC 73，上层平面 74 |
| 字体 | `/usr/share/fonts/source-han-sans-cn/SourceHanSansCN-Medium.otf` |
| 触摸 | `/dev/input/event1`，`chsc_cap_touch`（ABS_MT，槽 0） |
| GPIO 按键 | `/dev/input/event2`，`gpio-keys`（KEY_ESC/ENTER/UP/DOWN/LEFT/RIGHT） |
| 电源键 | `/dev/input/event0`，`rk805 pwrkey`，由系统处理 |
| 背光 | `/sys/class/backlight/backlight/brightness`（空闲亮度 5，程序记住更高的正常亮度） |
| 温度 | `/sys/class/thermal/thermal_zone0/temp`（毫摄氏度） |
| 部署目录 | `/userdata/flutter-monitor`（运行时包含 `pid`、`app.log`） |
| 其他接口 | `/usr/bin/evtest` 可用于输入设备排查 |

### 主机与部署工具

| 项目 | 值 |
| --- | --- |
| 主机系统 | Windows（PowerShell 5.1 及以上，已验证 Windows PowerShell `5.1.26100.9818`） |
| adb | Android Debug Bridge 1.0.41，platform-tools 37.0.0 |
| curl | curl 8.19.0（`curl.exe`） |
| tar | GNU tar 1.35 |
| 构建目录 | `build/3.35.1/`（工具、引擎和生成的产物都在此目录） |

### 工具链与引擎

| 项目 | 值 |
| --- | --- |
| Flutter / Dart | Flutter 3.35.1 / Dart 3.9.0 |
| Flutter Engine | `1e9a811bf8e70466596bcf0ea3a8b5adb5f17f7f`（flutter-ci `engine-aarch64-generic-debug`） |
| Embedder 头 | Flutter 3.35.1 源码的 `engine/src/flutter/shell/platform/embedder/embedder.h` |
| 交叉编译器 | Zig 0.13.0，`zig-windows-x86_64-0.13.0/zig.exe` |
| 目标三元组 | `aarch64-linux-gnu.2.31`（glibc 2.31） |
| Dart 前端编译 | `dart-sdk/bin/dartaotruntime.exe frontend_server_aot.dart.snapshot --sdk-root build/3.35.1/flutter_patched_sdk/ --target=flutter --output-dill build/3.35.1/kernel_blob.bin lib/main.dart` |
| 原生编译 | `zig cc -target aarch64-linux-gnu.2.31 -O2 -rdynamic -I build/3.35.1 runner.c -L build/3.35.1 -lflutter_engine -lc -o build/3.35.1/monitor` |
| Overlay 编译 | `zig cc -target aarch64-linux-gnu.2.31 -O2 overlay.c -o build/3.35.1/overlay` |

首次运行、从旧版本升级或清空 `build/` 后先运行 `./setup.ps1`，脚本会从 Google Storage 下载 Flutter Dart SDK、Windows 工具、patched SDK，从 flutter-ci 下载引擎，并从 Zig 官网下载 Zig 0.13.0。

## 构建与部署

在项目根目录下运行：

```powershell
./setup.ps1   # 首次或清空 build 后
./deploy.ps1  # 编译、推送并启动
```

`deploy.ps1` 会依次执行 `kernel.ps1` 和 `native.ps1`，停止旧的 `monitor`，然后向设备的 `/userdata/flutter-monitor/` 推送：

- `overlay`
- `monitor`
- `kernel_blob.bin`
- `libflutter_engine.so`
- `icudtl.dat`

推送后以 `nohup ./monitor >app.log 2>&1 &` 后台启动，把 PID 写入 `pid`，等待 3 秒打印 `app.log`，再执行 `./overlay` 将 fb0 显示到平面 74。程序仅后台运行，设备重启后需要重新执行 `./deploy.ps1`。

## 运行说明

CPU 根据 `/proc/stat` 两次采样计算，空闲包含 iowait。内存按 `MemTotal` 减 `MemAvailable` 计算。分区按 `statvfs` 总块数减空闲块数计算，包含保留块在分母内，因此与 `df` 的百分比可能有差异。普通用户可用空间为 `f_bavail`。温度来自 `thermal_zone0`。监控程序自身也计入资源消耗。

本板的 `hand_dev` 使用底层 DRM 平面。部署时 overlay 将 fb0 显示在 CRTC 73 的上层平面 74。此配置仅适用于当前固件。监控显示时独占 `event1` 和 `event2`，隐藏后约一秒释放。点击底栏、左右滑动均可切页，点击总览卡片可进入详情。向 `monitor` 发送 `USR1` / `USR2` 可切至下一页或上一页。

页面包含总览、CPU、内存、磁盘、动画、列表、方块七个标签页。动画页展示动态图形与全息线框立方体，可调速密度与暂停；列表页展示 100 项模拟数据，可滚动选择并查看详情；方块页默认为 AI 自动演示的俄罗斯方块，带霓虹方块、落点提示、消行动画和得分统计，可随时接管为玩家自己玩。

### 隐藏与恢复

隐藏监控并恢复原画面：

```sh
adb -s 70cda24084a538fe shell /userdata/flutter-monitor/overlay off
```

再次显示：

```sh
adb -s 70cda24084a538fe shell /userdata/flutter-monitor/overlay
```

### 信号

```sh
adb -s 70cda24084a538fe shell 'cd /userdata/flutter-monitor && kill -USR1 $(cat pid)'
adb -s 70cda24084a538fe shell 'cd /userdata/flutter-monitor && kill -USR2 $(cat pid)'
```

## GPIO 按键

左右在非方块页循环切换七页，返回键回到总览。上下在总览选择卡片，在详情循环切换三项指标，确认在所选详情和总览间切换。动画页上下调整密度、确认暂停/继续；列表页上下选择并滚动、确认查看/关闭详情。

方块页默认 AI 自动演示：确认键暂停/继续；按任意方向键或点按棋盘接管为玩家模式：左右移动、上旋转、下软降、确认硬降，触摸底部“左移/旋转/右移/落下”按钮同理，点“AI”按钮恢复自动演示。各页底栏与按钮也支持触摸操作。按住不连发。电源键由系统处理。
