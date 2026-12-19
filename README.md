# Mouse Dotter

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111111?logo=apple&logoColor=white)](#系统要求)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)](#从源码构建)
[![License: MIT](https://img.shields.io/badge/license-MIT-2ea44f)](LICENSE)

**简体中文** | [English](README.en.md)

一个原生 macOS 自动点击器和鼠标摆动器，功能上参考了 Green Dotter，但界面、源码和实现都是独立的。它只在本地运行：没有账号、没有遥测、没有许可证，也不会发起网络请求。

![Mouse Dotter 中文界面](screenshot-zh.png)

## 功能

### 点击模式（Click）

- 在选定的屏幕点位重复点击
- 或手动框选一个**安全区域**，在区域里随机选点点击
- 左键 / 右键可选
- 每次点击之间在 `Min` 和 `Max` 秒之间随机等待
- 可按时间或点击次数自动停止

### 摆动模式（Wiggle）

- 让指针沿着短而平滑的弯曲路径移动，不点击
- 可以画一个活动区域；不画时，以开始时的指针位置为中心、按“随机活动半径”移动
- 同样支持随机间隔、计时/按次数停止、活动暂停

### 通用

- **活动暂停**：真实鼠标或键盘输入会暂停会话，设置的时间后自动恢复；Mouse Dotter 自己的合成事件会被过滤
- **紧急停止**：按 `Esc` 或 `Control + Option + Command + S`，也可从菜单栏停止
- **Dock 与菜单栏图标**：应用会出现在 Dock；顶部菜单栏显示应用图标和 “Mouse Dotter” 名称，运行时名称后带 `●`
- **设置持久化**：间隔、停止条件、目标、语言都会记住
- **界面语言切换**：右上角 `EN / 中文` 即时切换并保存，不必重启
- 深色模式下自动跟随系统外观

## 下载与使用

仓库里的预构建版本：[`dist/MouseDotter-0.2.2-arm64.zip`](dist/MouseDotter-0.2.2-arm64.zip)。

1. 解压 `MouseDotter-0.2.2-arm64.zip`，把 `MouseDotter.app` 放到任意位置后双击打开。
2. 第一次运行需要授予**辅助功能**权限：
   - 在主窗口点 **Open System Settings**
   - 进入 **系统设置 → 隐私与安全性 → 辅助功能**
   - 打开 **Mouse Dotter**，回到主窗口看权限提示是否变绿
   - 如果没有变绿，点 **Re-check**
3. 选择 **点击** 或 **摆动**，设置目标与时间。
4. 按 **开始**。主窗口会隐藏。
5. 暂停：点菜单栏的 “Mouse Dotter ●” 状态项 → Pause，或移动真实鼠标 / 键盘触发自动暂停。
6. 停止：按 `Esc` 或 `⌃⌥⌘S`，或在菜单栏菜单里点 Stop / 点主窗口的 Stop。

> 选安全区域时，建议画在一个点击也无害的位置，不要画在删除、发送、支付之类的按钮上。

## 系统要求

- macOS 13 或更新版本
- Apple Silicon（arm64）——当前构建及仓库里的预构建包只包含 arm64
- 授予辅助功能权限（发送合成点击/移动指针需要）

## 从源码构建

需要 Xcode Command Line Tools 中的 Swift 5.9+ 工具链：

```sh
git clone https://github.com/BrohanTan/Mouse-Dotter.git
cd Mouse-Dotter
./build.sh
open MouseDotter.app
```

`build.sh` 会编译 `Sources/*.swift`、生成 `MouseDotter.app` 并做 ad-hoc 签名。图标由 `make_icon.py` 生成，生成好的 `Resources/AppIcon.icns` 已提交到仓库。

本地重新构建后代码签名会变化，macOS 可能要求重新授予辅助功能权限。

## 项目结构

```text
MouseDotter/
├── Sources/
│   ├── AppState.swift        # 会话状态机、CGEvent 点击/摆动、事件监听
│   ├── AppSettings.swift     # 设置模型、Codable 读取与屏幕坐标转换
│   ├── AppDelegate.swift     # 菜单栏图标、菜单、主窗口
│   ├── ContentView.swift     # SwiftUI 主界面
│   ├── Localization.swift    # 中英文文案与语言设置
│   ├── SelectionOverlay.swift# 全屏选点 / 框选区域覆盖层
│   └── main.swift            # AppKit 入口
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── dist/                     # 预构建 zip
├── build.sh                  # 编译 + 打包
├── make_icon.py              # 用 Pillow 生成图标
├── screenshot-zh.png
├── screenshot.png
├── LICENSE
└── README.en.md
```

## 实现说明

- 原生 Swift，无第三方运行时依赖。UI 用 SwiftUI，窗口、菜单栏和事件处理用 AppKit。
- 点击通过 `CGEvent` 的鼠标按下/抬起事件发送；移动通过连续的 `CGEvent` 鼠标移动事件完成。
- 活动暂停用 `CGEventTap` 的只监听事件流，不阻塞真实输入。Mouse Dotter 自己发送的事件带标记，避免把自己弄暂停。
- 多显示器坐标：内部统一使用 CoreGraphics 的全局屏幕坐标（左上角原点）。选区层会为每个 `NSScreen` 各建一个覆盖窗口，而不是用一个覆盖全桌面的合并窗口（后者会被系统移动/缩放，且在混合缩放率下坐标不可靠）；一次拖拽可以跨显示器完成，选区矩形在各屏上分别绘制。
- 设置存在 `UserDefaults`，包含 `language` 字段；旧版本没有该字段时会自动回退到系统语言。
- 代码和界面均为独立实现，**没有使用 Green Dotter 的源码、资源、文案、许可或更新系统**。

## 隐私

- 不联网，不包含分析、遥测、崩溃上报或自动更新。
- 只在本机保存设置和点击目标坐标。
- 需要辅助功能权限，仅用于发送点击/移动指针，以及监听真实输入来暂停。

## 限制

- 仅 macOS；仅 arm64。
- 未做 Developer ID 签名和 Apple 公证（ad-hoc 签名，适合本地/自用）。
- 同一时刻只支持一种模式，一次间隔只发送一次单击。
- 没有原版的日历式调度、宏录制/回放、配额/试用、购买等能力。
- 如果活动暂停对键盘输入不生效，请在 **系统设置 → 隐私与安全性 → 输入监控** 中也允许 Mouse Dotter，然后重新启动应用。

## 验证

本仓库的实现做过这些检查：

- `swiftc` release 构建通过，`codesign --verify --deep --strict` 通过。
- 用独立的浮动窗口作为点击接收器，Mouse Dotter 的会话点击能送达。
- 摆动会话运行 3 次动作，指针移动了约 55 点后按次数自动停止。
- 暂停 → 自动恢复 → `Esc` 停止的状态机流程通过。
- 真实事件监听能捕捉鼠标移动/滚轮并使运行中的会话暂停。
- 中文/English 切换、`UserDefaults` 读回与旧设置迁移通过。
- 多显示器模式（主屏 + 上方副屏）下，两个覆盖窗口分别准确覆盖 1470×956 和 2048×1152 的整块屏幕；跨屏拖拽和副屏点位选择返回的全局坐标正确。

## 许可

MIT，详见 [LICENSE](LICENSE)。

这不是 Green Dotter 的官方项目，也与原项目作者没有关联。
