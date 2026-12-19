# Mouse Dotter

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111111?logo=apple&logoColor=white)](#系统要求)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)](#从源码构建)
[![License: MIT](https://img.shields.io/badge/license-MIT-2ea44f)](LICENSE)

**简体中文** | [English](README.en.md)

一个原生 macOS 自动点击器和鼠标摆动器，支持固定点位、安全区域、随机间隔、活动暂停、全局快捷键、多显示器和中英文切换。完全在本地运行，不需要账号或联网。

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

- **活动暂停**：真实鼠标或键盘输入会暂停会话，设置的时间后自动恢复
- **紧急停止**：按 `Esc` 或 `Control + Option + Command + S`，也可从菜单栏停止
- **多显示器**：每块屏幕完整覆盖选区，可跨屏拖拽框选
- **Dock 与菜单栏图标**：应用会出现在 Dock；顶部菜单栏显示应用图标和 “Mouse Dotter” 名称，运行时名称后带 `●`
- **设置持久化**：间隔、停止条件、目标、语言都会记住
- **界面语言切换**：右上角 `EN / 中文` 即时切换并保存，不必重启
- 深色模式下自动跟随系统外观

## 一键安装

把下面这段 Prompt 发给你的 AI Agent（Claude Code、Codex、Cursor 等）：

```text
请在这台 macOS 上安装 Mouse Dotter：
1. 如果已有 Mouse Dotter 在运行，先让我退出旧版；不要直接结束进程。
2. 获取源码：git clone https://github.com/BrohanTan/Mouse-Dotter.git /tmp/Mouse-Dotter
3. 进入 /tmp/Mouse-Dotter，运行 ./build.sh（如果缺少 swiftc，先安装 Xcode Command Line Tools）。
4. 把生成的 MouseDotter.app 复制到 /Applications，并打开它。
5. 提醒我在“系统设置 → 隐私与安全性 → 辅助功能”里手动为 Mouse Dotter 打开权限。
6. 不要替我修改任何系统权限或安全设置。
```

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
│   ├── AppDelegate.swift     # Dock、菜单栏图标、菜单、主窗口
│   ├── ContentView.swift     # SwiftUI 主界面
│   ├── Localization.swift    # 中英文文案与语言设置
│   ├── SelectionOverlay.swift# 多屏选区覆盖层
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
- 活动暂停用 `CGEventTap` 的只监听事件流，不阻塞真实输入。
- 多显示器坐标统一使用 CoreGraphics 的全局屏幕坐标；每块屏幕各建一个覆盖窗口，支持跨屏框选。
- 设置保存在 `UserDefaults`。

## 许可

MIT，详见 [LICENSE](LICENSE)。
