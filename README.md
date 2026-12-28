# RV1126B 系统监控

针对 70cda24084a538fe 的 Buildroot ARM64 环境。使用 Flutter 3.35.1（Dart 3.9.0，Engine 1e9a811bf8e70466596bcf0ea3a8b5adb5f17f7f） 的 dart:ui 和 flutter-ci 调试引擎，通过 C Embedder 软件渲染到 /dev/fb0。依赖板载思源黑体和 720×1280 XR24 屏幕。

在 Windows PowerShell 7 下从本目录运行。首次、从旧版本升级或清空 build 后运行 ./setup.ps1 下载编译工具及引擎。运行 ./deploy.ps1 交叉编译、更新并启动程序。需要 adb、curl.exe、tar。仅后台运行，重启后需重新启动。

CPU 根据 /proc/stat 两次采样计算，空闲包含 iowait。内存按 MemTotal 减 MemAvailable 计算。分区按 statvfs 总块数减空闲块数计算，包含保留块在分母内，因此与 df 的百分比可能有差异。温度来自 thermal_zone0。监控程序自身也计入资源消耗。

本板的 hand_dev 使用底层 DRM 平面。部署时 overlay 将 fb0 显示在 CRTC 73 的上层平面 74。此配置仅适用于当前固件。监控显示时独占 event1 和 event2，隐藏后约一秒释放。点击底栏、左右滑动均可切页，点击总览卡片可进入详情。向 monitor 发送 USR1 / USR2 可切至下一页或上一页。

页面包含总览、CPU、内存、磁盘、动画、列表、方块七个标签页。动画页展示动态图形与全息线框立方体，可调速密度与暂停；列表页展示 100 项模拟数据，可滚动选择并查看详情；方块页默认为 AI 自动演示的俄罗斯方块，带霓虹方块、落点提示、消行动画和得分统计，可随时接管为玩家自己玩。

隐藏监控并恢复原画面：
    adb -s 70cda24084a538fe shell /userdata/flutter-monitor/overlay off
再次显示：
    adb -s 70cda24084a538fe shell /userdata/flutter-monitor/overlay



## GPIO 按键
左右在非方块页循环切换七页，返回键回到总览。上下在总览选择卡片，在详情循环切换三项指标，确认在所选详情和总览间切换。动画页上下调整密度、确认暂停/继续；列表页上下选择并滚动、确认查看/关闭详情。
方块页默认 AI 自动演示：确认键暂停/继续；按任意方向键或点按棋盘接管为玩家模式：左右移动、上旋转、下软降、确认硬降，触摸底部“左移/旋转/右移/落下”按钮同理，点“AI”按钮恢复自动演示。各页底栏与按钮也支持触摸操作。按住不连发。电源键由系统处理。
