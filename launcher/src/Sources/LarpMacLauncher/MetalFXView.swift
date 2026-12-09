import AppKit
import LarpLauncherCore

/// Apple MetalFX upscaling, frame interpolation, custom environment key-value editor,
/// and live command preview panel.
final class MetalFXViewBuilder {
    static func build(state: LauncherState) -> NSView {
        let lang = state.lang
        let cfg = state.config
        let rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 18

        // MetalFX Overlay readiness banner
        let hasFX = state.health.hasMetalFXOverlay
        let banner = noticeView(
            symbol: hasFX ? "wand.and.stars.inverse" : "exclamationmark.triangle.fill",
            tint: hasFX ? .systemPurple : .systemOrange,
            title: hasFX
                ? L10n.t("已检测到 Apple MetalFX 覆盖层 (victoryfx.dll + victoryfx.so)", "Apple MetalFX Overlay Detected (victoryfx.dll + victoryfx.so)", lang: lang)
                : L10n.t("尚未检测到 victoryfx.dll / victoryfx.so", "victoryfx.dll / victoryfx.so Not Found Yet", lang: lang),
            text: hasFX
                ? L10n.t("可直接通过 LARP_UPSCALER=metalfx / metalfx-temporal / metalfx-spatial 与 LARP_FRAME_GENERATOR=metalfx 启用，亦可通过下方自定义环境变量无缝对接新增实验开关。",
                         "Ready for LARP_UPSCALER=metalfx / metalfx-temporal / metalfx-spatial and LARP_FRAME_GENERATOR=metalfx. Use Custom Env below for any additional experimental flags.", lang: lang)
                : L10n.t("等待 MetalFX 覆盖层构建落地后即可生效；您现在仍可提前配置环境变量与自定义键值。",
                         "Will activate automatically once MetalFX overlay binaries are built in runtime/metal-overlay/.", lang: lang)
        )
        rootStack.addArrangedSubview(banner)
        banner.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Section 1: MetalFX Super Resolution
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("Apple MetalFX 超分辨率 (Super Resolution)", "Apple MetalFX Super Resolution", lang: lang),
            subtitle: L10n.t("对应 larp-gpu/src/metalfx.rs 的 LARP_UPSCALER 与 LARP_UPSCALER_SCALE 接口。",
                             "Maps directly to LARP_UPSCALER and LARP_UPSCALER_SCALE in larp-gpu/src/metalfx.rs.", lang: lang)
        ))

        let upItems = UpscalerBackend.allCases.map { $0.title(lang: lang) }
        let upPop = ActionPopUp(items: upItems, selectedIndex: UpscalerBackend.allCases.firstIndex(of: cfg.upscaler) ?? 0) { idx in
            state.updateConfig { $0.upscaler = UpscalerBackend.allCases[idx] }
        }
        let upRow = formRow(
            title: L10n.t("超分模式 (LARP_UPSCALER)", "Upscaler Mode (LARP_UPSCALER)", lang: lang),
            subtitle: L10n.t("推荐 metalfx（自动时域优先，回退空间）或 metalfx-spatial（最低显存开销）。",
                             "Recommended: metalfx (auto temporal-first) or metalfx-spatial (lowest memory overhead).", lang: lang),
            control: upPop
        )

        let scaleItems = UpscalerQuality.allCases.map { $0.title(lang: lang) }
        let scalePop = ActionPopUp(items: scaleItems, selectedIndex: UpscalerQuality.allCases.firstIndex(of: cfg.upscalerQuality) ?? 0) { idx in
            state.updateConfig { $0.upscalerQuality = UpscalerQuality.allCases[idx] }
        }
        let scaleRow = formRow(
            title: L10n.t("画质档位 (LARP_UPSCALER_SCALE)", "Quality Tier (LARP_UPSCALER_SCALE)", lang: lang),
            subtitle: L10n.t("16 GB 机器推荐 Balanced (0.58x) 或 Performance (0.50x)。",
                             "Balanced (0.58x) or Performance (0.50x) recommended on 16 GB Apple Silicon.", lang: lang),
            control: scalePop
        )

        let sharpValue = textLabel(cfg.sharpeningEnabled ? String(format: "%.2f", cfg.sharpeningAmount) : "off", font: Typo.digits, color: .secondaryLabelColor)
        let sharpSlider = ActionSlider(minValue: 0.0, maxValue: 1.0, value: cfg.sharpeningAmount, width: 130) { val in
            sharpValue.stringValue = String(format: "%.2f", val)
            state.updateConfig {
                $0.sharpeningEnabled = true
                $0.sharpeningAmount = val
            }
        }
        sharpSlider.isEnabled = cfg.sharpeningEnabled
        let sharpSwitch = ActionSwitch(isOn: cfg.sharpeningEnabled) { on in
            state.updateConfig { $0.sharpeningEnabled = on }
        }
        let sharpControls = NSStackView(views: [sharpSwitch, sharpSlider, sharpValue])
        sharpControls.orientation = .horizontal
        sharpControls.alignment = .centerY
        sharpControls.spacing = 8
        let sharpRow = formRow(
            title: L10n.t("超分锐化 (LARP_SHARPENING)", "Upscaler Sharpening (LARP_SHARPENING)", lang: lang),
            control: sharpControls
        )

        let upList = GroupedList(rows: [upRow, scaleRow, sharpRow])
        rootStack.addArrangedSubview(upList)
        upList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Section 2: Frame Interpolation / Generation
        rootStack.addArrangedSubview(sectionHeader(
            L10n.t("MetalFX 帧生成 / 插帧 (Frame Generation)", "MetalFX Frame Interpolation / Generation", lang: lang),
            subtitle: L10n.t("控制 LARP_FRAME_GENERATOR、LARP_FRAME_GENERATION 与 UI 无损合成。",
                             "Controls LARP_FRAME_GENERATOR, LARP_FRAME_GENERATION, and HUD-less frame pacing.", lang: lang)
        ))

        let fgGenItems = FrameGeneratorBackend.allCases.map { $0.title(lang: lang) }
        let fgGenPop = ActionPopUp(items: fgGenItems, selectedIndex: FrameGeneratorBackend.allCases.firstIndex(of: cfg.frameGenerator) ?? 0) { idx in
            state.updateConfig {
                let gen = FrameGeneratorBackend.allCases[idx]
                $0.frameGenerator = gen
                $0.frameGeneration = $0.frameGeneration.clamped(for: gen)
            }
        }
        let fgGenRow = formRow(
            title: L10n.t("插帧后端 (LARP_FRAME_GENERATOR)", "Frame Generator (LARP_FRAME_GENERATOR)", lang: lang),
            control: fgGenPop
        )

        let fgMultItems = FrameGenerationMultiplier.allCases.map { $0.title(lang: lang) }
        let clampedFG = cfg.frameGeneration.clamped(for: cfg.frameGenerator)
        let fgMultPop = ActionPopUp(items: fgMultItems, selectedIndex: FrameGenerationMultiplier.allCases.firstIndex(of: clampedFG) ?? 0) { idx in
            state.updateConfig {
                let picked = FrameGenerationMultiplier.allCases[idx]
                $0.frameGeneration = picked.clamped(for: $0.frameGenerator)
            }
        }
        let fgMultRow = formRow(
            title: L10n.t("插帧倍率 (LARP_FRAME_GENERATION)", "Frame Multiplier (LARP_FRAME_GENERATION)", lang: lang),
            subtitle: L10n.t("MetalFX / FSR / DittoSR 最高支持 2x（选择 3x/4x 将自动钳制为 2x）；需同时启用超分。", "MetalFX / FSR / DittoSR support up to 2x (3x/4x auto-clamped to 2x); requires an active upscaler.", lang: lang),
            control: fgMultPop
        )

        let hudlessRow = formRow(
            title: L10n.t("无 HUD 分离合成 (LARP_FG_HUDLESS)", "HUD-Less UI Separation (LARP_FG_HUDLESS)", lang: lang),
            subtitle: L10n.t("防止插帧导致游戏界面文字或小地图拖影（推荐开启）。", "Prevents HUD ghosting during frame generation (recommended on).", lang: lang),
            control: ActionSwitch(isOn: cfg.fgHudless) { on in state.updateConfig { $0.fgHudless = on } }
        )

        let paceRow = formRow(
            title: L10n.t("平滑帧步调 (LARP_FG_PACE_MADE)", "Smooth Frame Pacing (LARP_FG_PACE_MADE)", lang: lang),
            control: ActionSwitch(isOn: cfg.fgPaceMade) { on in state.updateConfig { $0.fgPaceMade = on } }
        )

        let fgList = GroupedList(rows: [fgGenRow, fgMultRow, hudlessRow, paceRow])
        rootStack.addArrangedSubview(fgList)
        fgList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        // Section 3: Custom Environment Key-Value Overrides
        let addBtn = capsuleButton(L10n.t("添加环境变量", "Add Variable", lang: lang), symbol: "plus") {
            state.updateConfig({ $0.customEnv.append(CustomEnvEntry(key: "LARP_METALFX_", value: "1", enabled: true)) }, clearPreset: false)
        }
        let envHeaderRow = NSStackView(views: [
            sectionHeader(
                L10n.t("自定义环境变量覆盖 (Custom Env)", "Custom Environment Variables", lang: lang),
                subtitle: L10n.t("最高优先级注入，便于直接测试新落地的 MetalFX / VIne / Wine 实验开关（如 WINEDEBUG、LARP_LOG）。",
                                 "Applied last with highest priority — ideal for testing new MetalFX / VIne / Wine flags.", lang: lang)
            ),
            addBtn,
        ])
        envHeaderRow.orientation = .horizontal
        envHeaderRow.alignment = .centerY
        envHeaderRow.distribution = .fill
        rootStack.addArrangedSubview(envHeaderRow)
        envHeaderRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        if cfg.customEnv.isEmpty {
            let emptyCard = CardView(radius: 12)
            let lbl = textLabel(
                L10n.t("暂无自定义环境变量。点击右上角“添加环境变量”可添加任意 KEY=VALUE 覆盖项。",
                       "No custom environment variables yet. Click 'Add Variable' to append KEY=VALUE overrides.", lang: lang),
                font: Typo.caption,
                color: .secondaryLabelColor
            )
            emptyCard.addSubview(lbl)
            pin(lbl, to: emptyCard, insets: NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
            rootStack.addArrangedSubview(emptyCard)
            emptyCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
        } else {
            var rows: [NSView] = []
            for entry in cfg.customEnv {
                let id = entry.id
                let check = ActionButton(title: "") {
                    state.updateConfig({ c in
                        if let i = c.customEnv.firstIndex(where: { $0.id == id }) {
                            c.customEnv[i].enabled.toggle()
                        }
                    }, clearPreset: false)
                }
                check.setButtonType(.switch)
                check.state = entry.enabled ? .on : .off

                let keyField = ActionTextField(text: entry.key, placeholder: "KEY", width: 220) { text in
                    state.updateConfig({ c in
                        if let i = c.customEnv.firstIndex(where: { $0.id == id }) {
                            c.customEnv[i].key = text
                        }
                    }, clearPreset: false)
                }
                keyField.font = Typo.mono

                let eqLabel = textLabel("=", font: Typo.mono, color: .secondaryLabelColor)

                let valField = ActionTextField(text: entry.value, placeholder: "VALUE") { text in
                    state.updateConfig({ c in
                        if let i = c.customEnv.firstIndex(where: { $0.id == id }) {
                            c.customEnv[i].value = text
                        }
                    }, clearPreset: false)
                }
                valField.font = Typo.mono
                valField.setContentHuggingPriority(.defaultLow, for: .horizontal)

                let delBtn = capsuleButton(L10n.t("删除", "Remove", lang: lang), symbol: "trash", size: .small) {
                    state.updateConfig({ c in c.customEnv.removeAll(where: { $0.id == id }) }, clearPreset: false)
                }

                let r = NSStackView(views: [check, keyField, eqLabel, valField, delBtn])
                r.orientation = .horizontal
                r.alignment = .centerY
                r.spacing = 8
                let wrap = NSView()
                wrap.addSubview(r)
                pin(r, to: wrap, insets: NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12))
                rows.append(wrap)
            }
            let envList = GroupedList(rows: rows)
            rootStack.addArrangedSubview(envList)
            envList.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
        }

        // Section 4: Live Final Command & Env Preview
        let previewText = CommandBuilder.build(config: cfg, action: .runGame).shellPreview
        let copyBtn = capsuleButton(L10n.t("复制命令", "Copy Command", lang: lang), symbol: "doc.on.doc", size: .small) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(previewText, forType: .string)
        }
        let previewHeader = NSStackView(views: [
            sectionHeader(L10n.t("最终启动命令与环境变量预览", "Final Command & Environment Preview", lang: lang)),
            copyBtn,
        ])
        previewHeader.orientation = .horizontal
        previewHeader.alignment = .centerY
        rootStack.addArrangedSubview(previewHeader)
        previewHeader.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        let previewCard = CardView(radius: 12)
        previewCard.fill = .consoleBackground
        let monoLabel = textLabel(previewText, font: Typo.mono, color: NSColor(white: 0.90, alpha: 1.0), wraps: true)
        monoLabel.isSelectable = true
        previewCard.addSubview(monoLabel)
        pin(monoLabel, to: previewCard, insets: NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14))
        rootStack.addArrangedSubview(previewCard)
        previewCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true

        return rootStack
    }
}
