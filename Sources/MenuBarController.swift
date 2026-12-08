import Cocoa
import Combine
import SwiftUI

enum MenuBarIconRenderer {
    static func makeDesignBImage(snapshot: G3Snapshot) -> NSImage {
        let mode = snapshot.mode
        let pct = snapshot.relativePercent ?? 0
        let isLow = (mode == .wireless || mode == .awaitingBattery) && snapshot.relativePercent != nil && pct <= 20
        let isCharging = (mode == .charging)
        let isWired = (mode == .wired)
        let isOffline = (mode == .offline || mode == .missing || mode == .error || mode == .unknown)

        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            let fgColor: NSColor
            let fillColor: NSColor
            let alpha: CGFloat

            if isLow {
                fgColor = .systemRed
                fillColor = .systemRed
                alpha = 1.0
            } else if isCharging {
                fgColor = .labelColor
                fillColor = .systemGreen
                alpha = 1.0
            } else if isOffline {
                fgColor = .black
                fillColor = .black
                alpha = 0.45
            } else {
                fgColor = .black
                fillColor = .black
                alpha = 1.0
            }

            ctx.saveGState()
            ctx.setAlpha(alpha)

            let effectivePct: Int
            if isWired || isCharging {
                effectivePct = 100
            } else if isOffline || snapshot.relativePercent == nil {
                effectivePct = 0
            } else {
                effectivePct = max(0, min(100, pct))
            }

            // Inner liquid fill clipped to symmetrical mouse interior
            if effectivePct > 0 {
                let clipRect = CGRect(x: 5.7, y: 3.0, width: 6.6, height: 12.0)
                let clipPath = CGPath(roundedRect: clipRect, cornerWidth: 3.3, cornerHeight: 3.3, transform: nil)
                ctx.saveGState()
                ctx.addPath(clipPath)
                ctx.clip()

                let fillH = CGFloat(effectivePct) / 100.0 * 11.8
                let fillY = 14.9 - fillH
                fillColor.withAlphaComponent(isCharging || isLow ? 0.92 : 0.85).setFill()
                ctx.fill(CGRect(x: 5.5, y: fillY, width: 7.0, height: fillH + 0.6))
                ctx.restoreGState()
            }

            // Wired top cable stem
            if isWired {
                let stem = NSBezierPath()
                stem.move(to: NSPoint(x: 9.0, y: 0.4))
                stem.line(to: NSPoint(x: 9.0, y: 2.1))
                stem.lineWidth = 1.4
                stem.lineCapStyle = .round
                fgColor.setStroke()
                stem.stroke()
            }

            // Outer G3 symmetrical capsule
            let bodyRect = isWired
                ? NSRect(x: 4.5, y: 2.5, width: 9.0, height: 13.5)
                : NSRect(x: 4.5, y: 1.8, width: 9.0, height: 14.4)
            let outline = NSBezierPath(roundedRect: bodyRect, xRadius: 4.5, yRadius: 4.5)
            outline.lineWidth = 1.35
            if isOffline {
                let pattern: [CGFloat] = [2.2, 1.6]
                outline.setLineDash(pattern, count: 2, phase: 0)
            }
            fgColor.setStroke()
            outline.stroke()

            // Scroll wheel pill
            let wheelRect = NSRect(x: 8.25, y: 3.3, width: 1.5, height: 2.2)
            let wheelPath = NSBezierPath(roundedRect: wheelRect, xRadius: 0.75, yRadius: 0.75)
            if effectivePct > 82 && !isCharging {
                ctx.saveGState()
                ctx.setBlendMode(.destinationOut)
                NSColor.black.setFill()
                wheelPath.fill()
                ctx.restoreGState()
            } else {
                fgColor.setFill()
                wheelPath.fill()
            }

            // Charging knockout lightning bolt
            if isCharging {
                let bolt = NSBezierPath()
                bolt.move(to: NSPoint(x: 9.6, y: 5.8))
                bolt.line(to: NSPoint(x: 7.3, y: 9.6))
                bolt.line(to: NSPoint(x: 9.1, y: 9.6))
                bolt.line(to: NSPoint(x: 8.4, y: 12.9))
                bolt.line(to: NSPoint(x: 11.0, y: 8.8))
                bolt.line(to: NSPoint(x: 9.2, y: 8.8))
                bolt.close()
                NSColor.white.setFill()
                bolt.fill()
            }

            ctx.restoreGState()
            return true
        }

        image.isTemplate = !(isLow || isCharging)
        return image
    }
}

@MainActor
final class MenuBarController: NSObject {
    private let vm: G3ViewModel
    private let onOpenSettings: () -> Void
    private let onQuit: () -> Void

    private let statusItem: NSStatusItem
    private let popover: NSPopover
    private var cancellables = Set<AnyCancellable>()

    init(vm: G3ViewModel, onOpenSettings: @escaping () -> Void, onQuit: @escaping () -> Void) {
        self.vm = vm
        self.onOpenSettings = onOpenSettings
        self.onQuit = onQuit

        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.popover = NSPopover()
        super.init()

        popover.behavior = .transient
        popover.animates = true
        popover.contentSize = NSSize(width: 276, height: 342)
        popover.contentViewController = NSHostingController(
            rootView: MenuBarPopoverView(
                vm: vm,
                onOpenSettings: { [weak self] in
                    self?.popover.performClose(nil)
                    self?.onOpenSettings()
                },
                onQuit: onQuit
            )
        )

        if let button = statusItem.button {
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(togglePopover(_:))
        }

        vm.$snapshot
            .combineLatest(vm.$showMenuBarPercent)
            .receive(on: RunLoop.main)
            .sink { [weak self] snapshot, showPercent in
                self?.updateStatusItem(snapshot: snapshot, showPercent: showPercent)
            }
            .store(in: &cancellables)

        updateStatusItem(snapshot: vm.snapshot, showPercent: vm.showMenuBarPercent)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func updateStatusItem(snapshot: G3Snapshot, showPercent: Bool) {
        guard let button = statusItem.button else { return }
        button.image = MenuBarIconRenderer.makeDesignBImage(snapshot: snapshot)

        guard showPercent else {
            button.title = ""
            button.attributedTitle = NSAttributedString(string: "")
            return
        }

        let label: String
        var color: NSColor = .labelColor
        switch snapshot.mode {
        case .wired:
            label = " 有线"
        case .charging:
            if let pct = snapshot.relativePercent {
                label = " \(pct)%"
            } else {
                label = " 充电"
            }
        case .wireless, .awaitingBattery:
            if let pct = snapshot.relativePercent {
                label = " \(pct)%"
                if pct <= 20 {
                    color = .systemRed
                }
            } else {
                label = " --"
            }
        case .offline, .missing, .error, .unknown:
            label = " —"
            color = .secondaryLabelColor
        }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        button.attributedTitle = NSAttributedString(
            string: label,
            attributes: [
                .font: font,
                .foregroundColor: color
            ]
        )
    }
}

struct MenuBarPopoverView: View {
    @ObservedObject var vm: G3ViewModel
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    private var batteryLabel: String {
        switch vm.snapshot.mode {
        case .wired: return "有线"
        case .charging:
            if let pct = vm.snapshot.relativePercent { return "\(pct)%" }
            return "充电中"
        case .wireless, .awaitingBattery:
            if let pct = vm.snapshot.relativePercent { return "\(pct)%" }
            return "--"
        default:
            return "离线"
        }
    }

    private var batteryColor: Color {
        switch vm.snapshot.mode {
        case .charging: return .green
        case .wired: return .teal
        case .wireless, .awaitingBattery:
            if let pct = vm.snapshot.relativePercent, pct <= 20 { return .red }
            return .primary
        default:
            return .secondary
        }
    }

    private var activePresetId: String? {
        guard vm.snapshot.buttonsValid else { return nil }
        return G3ButtonCatalog.matchingPreset(for: vm.snapshot.settings.buttons)?.id
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MCHOSE G3")
                        .font(.system(size: 13, weight: .semibold))
                    Text(vm.snapshot.mode.displayLabel)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(batteryLabel)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(batteryColor)
                    .monospacedDigit()
            }

            // Stats row
            HStack(spacing: 8) {
                statBox(
                    title: "当前 DPI",
                    value: vm.snapshot.configurationValid
                        ? "档位 \(vm.snapshot.settings.currentStage) · \(vm.snapshot.settings.activeStage?.dpiX ?? 0)"
                        : "--"
                )
                statBox(
                    title: "回报率",
                    value: vm.snapshot.configurationValid
                        ? "\(vm.snapshot.settings.reportRate) Hz"
                        : "--"
                )
            }

            // Quick hardware button presets
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("侧键硬件预设")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if vm.isApplying {
                        ProgressView()
                            .controlSize(.mini)
                    }
                }
                HStack(spacing: 6) {
                    ForEach(G3ButtonCatalog.presets) { preset in
                        let isActive = activePresetId == preset.id
                        Button {
                            vm.applyButtonPreset(preset)
                        } label: {
                            Text(preset.shortName)
                                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(isActive ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06))
                                .foregroundStyle(isActive ? Color.accentColor : Color.primary)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(preset.name)
                        .disabled(vm.isApplying || !vm.snapshot.configurationValid)
                    }
                }
                if let fb = vm.applyFeedback {
                    Text(fb)
                        .font(.system(size: 10.5))
                        .foregroundStyle(vm.applySucceeded ? Color.secondary : Color.red)
                        .lineLimit(1)
                }
            }

            Divider()

            // Display toggles
            VStack(alignment: .leading, spacing: 6) {
                Toggle("显示桌面小组件", isOn: $vm.showDesktopWidget)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Toggle("菜单栏显示电量文字", isOn: $vm.showMenuBarPercent)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Toggle("开机自启动", isOn: Binding(
                    get: { vm.launchAtLogin },
                    set: { vm.setLaunchAtLogin($0) }
                ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .font(.system(size: 12))

            Divider()

            // Actions
            HStack(spacing: 6) {
                popoverActionButton(title: "刷新", systemImage: "arrow.clockwise") {
                    vm.refresh()
                }
                popoverActionButton(title: "设置", systemImage: "slider.horizontal.3", action: onOpenSettings)
                popoverActionButton(title: "退出", systemImage: "power", isDanger: true, action: onQuit)
            }
        }
        .padding(14)
        .frame(width: 276)
    }

    private func statBox(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func popoverActionButton(title: String, systemImage: String, isDanger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isDanger ? Color.red : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(isDanger ? Color.red.opacity(0.08) : Color.primary.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
