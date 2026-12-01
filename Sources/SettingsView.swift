import Cocoa
import SwiftUI

private enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "常规与 DPI"
    case buttons = "按键自定义"

    var id: String { rawValue }
}

struct SettingsView: View {
    @ObservedObject var vm: G3ViewModel
    @State private var selectedTab: SettingsTab = .general
    @State private var customEditorButton: G3PhysicalButton? = nil

    private let rates = [125, 250, 500, 1000]

    private func stageColorBinding(_ index: Int) -> Binding<Color> {
        Binding<Color>(
            get: {
                let s = vm.draftSettings.stages[index]
                return Color(red: Double(s.r) / 255.0, green: Double(s.g) / 255.0, blue: Double(s.b) / 255.0)
            },
            set: { newColor in
                let ns = NSColor(newColor).usingColorSpace(.sRGB) ?? NSColor.white
                vm.draftSettings.stages[index].r = UInt8(clamping: Int(round(ns.redComponent * 255)))
                vm.draftSettings.stages[index].g = UInt8(clamping: Int(round(ns.greenComponent * 255)))
                vm.draftSettings.stages[index].b = UInt8(clamping: Int(round(ns.blueComponent * 255)))
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("迈从 G3 鼠标设置")
                        .font(.headline)
                    HStack(spacing: 8) {
                        Text(vm.snapshot.mode.displayLabel)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let pct = vm.snapshot.relativePercent {
                            Text("电量 \(pct)%")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(pct <= 20 ? .red : .green)
                        }
                    }
                }
                Spacer()
                Button("重新读取") {
                    vm.refresh()
                }
            }
            .padding(.horizontal)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .background(Color(nsColor: .windowBackgroundColor))

            Picker("", selection: $selectedTab) {
                ForEach(SettingsTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal)
            .padding(.bottom, 12)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !vm.snapshot.configurationValid {
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("鼠标当前未唤醒或暂未读到配置，请晃动鼠标后点击右上角“重新读取”。")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                        .padding(10)
                        .background(Color.orange.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    if selectedTab == .general {
                        generalTabContent
                    } else {
                        buttonsTabContent
                    }
                }
                .padding()
            }

            Divider()

            HStack {
                if let feedback = vm.applyFeedback {
                    Text(feedback)
                        .font(.caption)
                        .foregroundStyle(vm.applySucceeded ? Color.secondary : Color.red)
                }
                Spacer()
                Button(vm.isApplying ? "写入中…" : "应用到鼠标") {
                    vm.applySettings()
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.isApplying || !vm.snapshot.configurationValid || !vm.hasLeftClickAssigned)
            }
            .padding()
        }
        .frame(width: 500, height: 580)
    }

    @ViewBuilder
    private var generalTabContent: some View {
        // Report rate
        VStack(alignment: .leading, spacing: 6) {
            Text("回报率 (Polling Rate)")
                .font(.subheadline.weight(.semibold))
            Picker("", selection: $vm.draftSettings.reportRate) {
                ForEach(rates, id: \.self) { r in
                    Text("\(r) Hz").tag(r)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }

        // Sleep & Debounce
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("休眠时间：\(vm.draftSettings.sleepMinutes) 分钟")
                    .font(.subheadline.weight(.semibold))
                Stepper("", value: $vm.draftSettings.sleepMinutes, in: 1...30)
                    .labelsHidden()
            }
            Spacer()
            VStack(alignment: .leading, spacing: 4) {
                Text("按键消抖：\(vm.draftSettings.debounceMs) ms")
                    .font(.subheadline.weight(.semibold))
                Stepper("", value: $vm.draftSettings.debounceMs, in: 1...14)
                    .labelsHidden()
            }
        }

        // Motion toggles
        HStack(spacing: 24) {
            Toggle("直线修正", isOn: $vm.draftSettings.angleSnap)
            Toggle("波纹控制", isOn: $vm.draftSettings.ripple)
        }

        Divider()

        // DPI Stages
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("DPI 档位 (\(vm.draftSettings.stageCount) 档)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Stepper("", value: $vm.draftSettings.stageCount, in: 1...6)
                    .labelsHidden()
            }

            ForEach(0..<vm.draftSettings.stageCount, id: \.self) { idx in
                HStack(spacing: 10) {
                    Text("档位 \(idx + 1)")
                        .font(.callout.monospacedDigit())
                        .frame(width: 50, alignment: .leading)

                    if vm.draftSettings.currentStage == idx + 1 {
                        Text("当前")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.18))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }

                    Spacer()

                    Text("\(vm.draftSettings.stages[idx].dpiX) DPI")
                        .font(.callout.monospacedDigit())
                        .frame(width: 80, alignment: .trailing)

                    Stepper("", value: Binding(
                        get: { vm.draftSettings.stages[idx].dpiX },
                        set: { val in
                            let clamped = min(12000, max(100, val))
                            vm.draftSettings.stages[idx].dpiX = clamped
                            vm.draftSettings.stages[idx].dpiY = clamped
                        }
                    ), in: 100...12000, step: 100)
                    .labelsHidden()

                    ColorPicker("", selection: stageColorBinding(idx), supportsOpacity: false)
                        .labelsHidden()
                }
                .padding(.vertical, 3)
            }
        }
    }

    @ViewBuilder
    private var buttonsTabContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Quick presets bar
            VStack(alignment: .leading, spacing: 6) {
                Text("快速预设（写入鼠标板载内存）")
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 8) {
                    ForEach(G3ButtonCatalog.presets) { preset in
                        Button(preset.shortName) {
                            vm.draftSettings.buttons = preset.buttons
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    Spacer()
                }
            }

            if !vm.hasLeftClickAssigned {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .foregroundStyle(.orange)
                    Text("警告：当前没有任何按键映射为“左键”，为防止无法点击，请至少保留一个左键。")
                        .font(.caption)
                        .foregroundStyle(.primary)
                }
                .padding(10)
                .background(Color.orange.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            Divider()

            VStack(spacing: 8) {
                ForEach(G3PhysicalButton.allCases) { button in
                    buttonRow(for: button)
                }
            }

            Text("提示：修改后点击右下角“应用到鼠标”即可写入板载闪存，关闭软件或重启电脑后依然生效。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
        }
    }

    private func buttonRow(for button: G3PhysicalButton) -> some View {
        let idx = button.rawValue
        let currentCode = idx < vm.draftSettings.buttons.count ? vm.draftSettings.buttons[idx] : button.defaultCode
        let isDefault = currentCode == button.defaultCode

        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(button.title)
                        .font(.subheadline.weight(.semibold))
                    if !isDefault {
                        Text("已修改")
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.16))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }
                }
                Text(button.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                ForEach(G3ButtonCategory.allCases) { category in
                    Menu(category.rawValue) {
                        ForEach(G3ButtonCatalog.options(for: category)) { opt in
                            Button {
                                vm.draftSettings.buttons[idx] = opt.code
                            } label: {
                                if opt.code == currentCode {
                                    Label(opt.title, systemImage: "checkmark")
                                } else {
                                    Text(opt.title)
                                }
                            }
                        }
                    }
                }
                Divider()
                Button("自定义组合键…") {
                    customEditorButton = button
                }
                Button("恢复此键默认 (\(G3ButtonCatalog.displayName(for: button.defaultCode)))") {
                    vm.draftSettings.buttons[idx] = button.defaultCode
                }
            } label: {
                Text(G3ButtonCatalog.displayName(for: currentCode))
                    .font(.callout)
                    .frame(minWidth: 165, alignment: .trailing)
            }
            .menuStyle(.borderedButton)
            .fixedSize()
            .popover(
                isPresented: Binding(
                    get: { customEditorButton == button },
                    set: { shown in if !shown && customEditorButton == button { customEditorButton = nil } }
                ),
                arrowEdge: .trailing
            ) {
                CustomShortcutPopover(
                    initialCode: currentCode,
                    onSave: { newCode in
                        vm.draftSettings.buttons[idx] = newCode
                        customEditorButton = nil
                    },
                    onCancel: {
                        customEditorButton = nil
                    }
                )
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

private struct CustomShortcutPopover: View {
    @State private var useCtrl: Bool
    @State private var useAlt: Bool
    @State private var useShift: Bool
    @State private var useCmd: Bool
    @State private var selectedKey: UInt8

    let onSave: (G3ButtonCode) -> Void
    let onCancel: () -> Void

    init(initialCode: G3ButtonCode, onSave: @escaping (G3ButtonCode) -> Void, onCancel: @escaping () -> Void) {
        self.onSave = onSave
        self.onCancel = onCancel

        if initialCode.b0 == 0x00 && initialCode.b1 != 0 && initialCode.b2 != 0 && initialCode.b3 == 0 {
            _useCtrl = State(initialValue: (initialCode.b1 & 0x01) != 0)
            _useShift = State(initialValue: (initialCode.b1 & 0x02) != 0)
            _useAlt = State(initialValue: (initialCode.b1 & 0x04) != 0)
            _useCmd = State(initialValue: (initialCode.b1 & 0x08) != 0)
            _selectedKey = State(initialValue: initialCode.b2)
        } else if initialCode.b0 == 0x00 && initialCode.b1 == 0 && initialCode.b2 == 0 && initialCode.b3 != 0 {
            _useCtrl = State(initialValue: false)
            _useShift = State(initialValue: false)
            _useAlt = State(initialValue: false)
            _useCmd = State(initialValue: false)
            _selectedKey = State(initialValue: initialCode.b3)
        } else {
            _useCtrl = State(initialValue: false)
            _useShift = State(initialValue: false)
            _useAlt = State(initialValue: false)
            _useCmd = State(initialValue: true)
            _selectedKey = State(initialValue: 0x1A) // W
        }
    }

    private var modifierMask: UInt8 {
        var mask: UInt8 = 0
        if useCtrl { mask |= 0x01 }
        if useShift { mask |= 0x02 }
        if useAlt { mask |= 0x04 }
        if useCmd { mask |= 0x08 }
        return mask
    }

    private var previewCode: G3ButtonCode {
        G3ButtonCatalog.makeShortcut(modifiers: modifierMask, hidKey: selectedKey)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("自定义键盘快捷键")
                .font(.headline)

            HStack(spacing: 8) {
                Toggle("⌘ Cmd", isOn: $useCmd)
                Toggle("⌃ Ctrl", isOn: $useCtrl)
                Toggle("⌥ Opt", isOn: $useAlt)
                Toggle("⇧ Shift", isOn: $useShift)
            }
            .toggleStyle(.button)
            .controlSize(.small)

            HStack {
                Text("按键：")
                    .font(.subheadline)
                Picker("", selection: $selectedKey) {
                    ForEach(G3ButtonCatalog.selectableKeys) { key in
                        Text(key.name).tag(key.hidCode)
                    }
                }
                .labelsHidden()
                .frame(width: 120)
                Spacer()
                Text(G3ButtonCatalog.displayName(for: previewCode))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }

            HStack {
                Button("取消", action: onCancel)
                Spacer()
                Button("确定") {
                    onSave(previewCode)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(14)
        .frame(width: 280)
    }
}
