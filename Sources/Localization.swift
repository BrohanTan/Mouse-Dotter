import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case english = "en"
    case chinese = "zh"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .english: return "EN"
        case .chinese: return "中文"
        }
    }

    static let systemDefault: AppLanguage = {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        return preferred.hasPrefix("zh") ? .chinese : .english
    }()
}

enum L10n {
    private static let chinese: [String: String] = [
        "Local auto-clicker & mouse jiggler": "本地自动点击器 & 鼠标摆动器",
        "READY": "就绪",
        "RUNNING": "运行中",
        "PAUSED": "已暂停",
        "Ready": "就绪",
        "Running — clicking": "运行中 — 点击",
        "Running — wiggling": "运行中 — 摆动",
        "Paused": "已暂停",
        "Paused by your activity": "因你的操作而暂停",
        "Configure a target and press Start.": "配置目标后按“开始”。",
        "Elapsed %@.": "已运行 %@。",
        "%d %@ so far · elapsed %@.": "已完成 %d %@ · 用时 %@。",
        "Last session: %d %@ in %@.": "上次：%d %@，用时 %@。",
        "Resuming in %.1f s — more input resets the wait.": "%.1f 秒后恢复 — 有新输入会重新计时。",
        "Accessibility permission granted": "已授予辅助功能权限",
        "Accessibility permission is required": "需要辅助功能权限",
        "Mouse Dotter needs it to send clicks, move the pointer, and pause when you take over.": "Mouse Dotter 需要它来发送点击、移动指针，并在你接手时暂停。",
        "Open System Settings": "打开系统设置",
        "Re-check": "重新检查",
        "Mode": "模式",
        "Click": "点击",
        "Wiggle": "摆动",
        "Click repeatedly at a chosen point, or at random points inside an area you draw. A random pause separates every click.": "在选定的点或手绘区域内的随机位置重复点击。每次点击之间有随机间隔。",
        "Move the pointer along a short, smooth, random path without clicking. It can stay near the pointer's start position, or move inside a chosen area.": "沿一条短小、平滑的随机路径移动指针，不产生点击。它可以围绕初始指针位置活动，也可以在选定区域内移动。",
        "Target": "目标",
        "Pick Point": "选择点位",
        "Draw Click Area": "绘制点击区域",
        "Draw Wiggle Area": "绘制摆动区域",
        "Clear": "清除",
        "Click area": "点击区域",
        "Wiggle area": "摆动区域",
        "Click point": "点击点位",
        "No click point or area selected yet": "尚未选择点击点位或区域",
        "No area selected": "尚未绘制区域",
        "Mouse button": "鼠标按键",
        "Left click": "左键",
        "Right click": "右键",
        "Random walk radius": "随机活动半径",
        "Pick a single screen point, or draw a safe rectangle. With an area selected, each click lands at a random point inside it.": "可以只选一个屏幕点位，也可以画一个安全矩形。选定区域后，每次点击都会落在区域内的随机位置。",
        "The selected area becomes the movement bounds. With no area, the pointer moves around its start position using the radius above.": "所选区域会成为指针的活动边界。未选择区域时，指针会以上方的半径围绕起始位置移动。",
        "Click timing": "点击节奏",
        "Wiggle timing": "摆动节奏",
        "Min": "最小",
        "Max": "最大",
        "s": "秒",
        "px": "像素",
        "Each action waits a random time between Min and Max.": "每次动作的等待时间会在最小值与最大值之间随机取值。",
        "Stopping": "停止条件",
        "Off": "关闭",
        "After time": "计时结束",
        "After count": "按次数",
        "Runs until you pause or stop it.": "持续运行，直到你暂停或停止。",
        "Stop after": "经过",
        "minutes": "分钟",
        "Pause when I use the mouse or keyboard": "我操作鼠标或键盘时暂停",
        "Resume %.1f s after activity stops": "活动停止 %.1f 秒后恢复",
        "Mouse Dotter's own click and pointer moves are ignored. Any real input pauses the run.": "Mouse Dotter 自己产生的点击和指针移动会被忽略；任何真实输入都会暂停运行。",
        "While running, press Esc or ⌃⌥⌘S to stop. The main window hides when a run starts.": "运行时按 Esc 或 ⌃⌥⌘S 可停止。开始时主窗口会自动隐藏。",
        "Pause": "暂停",
        "Resume": "继续",
        "Start": "开始",
        "Stop": "停止",
        "Esc stops a run": "Esc 可停止运行",
        "Esc / ⌃⌥⌘S stops": "Esc / ⌃⌥⌘S 停止",
        "clicks": "次点击",
        "wiggles": "次摆动",
        "click": "点击",
        "wiggle": "摆动",
        "Stop after %d %@": "执行 %d %@ 后停止",
        "Language": "语言",

        // User-facing notices
        "Turn on Mouse Dotter in System Settings → Privacy & Security → Accessibility, then come back.": "请在“系统设置 → 隐私与安全性 → 辅助功能”中打开 Mouse Dotter，然后回来。",
        "Target cleared.": "已清除目标。",
        "Stop the running session before choosing a new target.": "请先停止当前运行，再选择新目标。",
        "Click point set at %.0f, %.0f.": "已设点击点位：%.0f, %.0f。",
        "Area set: %.0f × %.0f.": "已设区域：%.0f × %.0f。",
        "Selection cancelled.": "已取消选择。",
        "Accessibility access is required before Mouse Dotter can click or move the pointer.": "Mouse Dotter 需要辅助功能权限才能点击或移动指针。",
        "Choose a click point or draw a click area first.": "请先选择点击点位或绘制点击区域。",
        "Time limit reached — stopped.": "已达到时间限制，已停止。",
        "Stopped after %d %@.": "已执行 %d %@，自动停止。",
        "No click target is available.": "没有可用的点击目标。",
        "Stopped by keyboard.": "已通过键盘停止。",
        "Click anywhere to choose the click point · Esc to cancel": "点击任意位置选择点击点位 · Esc 取消",
        "Drag a rectangle to choose the click area · Esc to cancel": "拖拽矩形选择点击区域 · Esc 取消",

        // Menu bar
        "Open Mouse Dotter": "打开 Mouse Dotter",
        "Quit Mouse Dotter": "退出 Mouse Dotter",
        "About Mouse Dotter": "关于 Mouse Dotter",
        "Hide Mouse Dotter": "隐藏 Mouse Dotter",
        "Edit": "编辑",
        "Undo": "撤销",
        "Redo": "重做",
        "Cut": "剪切",
        "Copy": "复制",
        "Paste": "粘贴",
        "Select All": "全选",
        "Mouse Dotter is idle": "Mouse Dotter 空闲中",
        "Mouse Dotter is running": "Mouse Dotter 运行中",
        "New session": "新会话",
        "The language of the interface. The setting is saved on this Mac.": "界面语言。此设置会保存在这台 Mac 上。",
    ]

    static func text(_ key: String, language: AppLanguage) -> String {
        guard language == .chinese else { return key }
        return chinese[key] ?? key
    }
}

extension AppSettings {
    func text(_ key: String) -> String {
        L10n.text(key, language: language)
    }
}
