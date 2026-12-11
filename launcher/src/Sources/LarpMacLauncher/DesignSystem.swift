import AppKit

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/RoomViews.swift (Apple HIG AppKit design system & macOS 26+ Liquid Glass chrome)

/// System typography matching native Apple Silicon macOS apps: SF Pro for hierarchy,
/// SF Mono for commands/logs, tabular digits for metrics and sizes.
enum Typo {
    static func style(_ style: NSFont.TextStyle, _ weight: NSFont.Weight = .regular) -> NSFont {
        let base = NSFont.preferredFont(forTextStyle: style)
        guard weight != .regular else { return base }
        return NSFont.systemFont(ofSize: base.pointSize, weight: weight)
    }

    static var largeTitle: NSFont { .systemFont(ofSize: 25, weight: .bold) }
    static var sectionTitle: NSFont { .systemFont(ofSize: 15, weight: .semibold) }
    static var body: NSFont { style(.body) }
    static var bodyEmphasized: NSFont { style(.body, .semibold) }
    static var caption: NSFont { style(.subheadline) }
    static var smallCaption: NSFont { .systemFont(ofSize: 11, weight: .regular) }
    static var digits: NSFont { .monospacedDigitSystemFont(ofSize: 12, weight: .medium) }
    static var metricValue: NSFont { .monospacedDigitSystemFont(ofSize: 20, weight: .bold) }
    static var mono: NSFont { .monospacedSystemFont(ofSize: 11.5, weight: .regular) }
}

extension NSColor {
    static let groupFill = NSColor(name: "LarpGroupFill") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.055)
            : NSColor(white: 0, alpha: 0.038)
    }

    static let rowHover = NSColor(name: "LarpRowHover") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.08)
            : NSColor(white: 0, alpha: 0.055)
    }

    static let rowPressed = NSColor(name: "LarpRowPressed") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.13)
            : NSColor(white: 0, alpha: 0.095)
    }

    static let consoleBackground = NSColor(name: "LarpConsoleBg") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 0.075, green: 0.085, blue: 0.105, alpha: 1.0)
            : NSColor(red: 0.10, green: 0.11, blue: 0.135, alpha: 1.0)
    }
}

func textLabel(_ text: String, font: NSFont = Typo.body, color: NSColor = .labelColor, wraps: Bool = false) -> NSTextField {
    let label = wraps ? NSTextField(wrappingLabelWithString: text) : NSTextField(labelWithString: text)
    label.font = font
    label.textColor = color
    if !wraps { label.lineBreakMode = .byTruncatingTail }
    return label
}

func symbolView(
    _ name: String,
    pointSize: CGFloat = 13,
    weight: NSFont.Weight = .regular,
    color: NSColor? = nil,
    scale: NSImage.SymbolScale = .medium
) -> NSImageView {
    let view = NSImageView()
    view.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: pointSize, weight: weight, scale: scale))
    view.contentTintColor = color
    view.setContentHuggingPriority(.required, for: .horizontal)
    view.setContentCompressionResistancePriority(.required, for: .horizontal)
    return view
}

func pin(_ view: NSView, to container: NSView, insets: NSEdgeInsets = NSEdgeInsetsZero) {
    view.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
        view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: insets.left),
        view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -insets.right),
        view.topAnchor.constraint(equalTo: container.topAnchor, constant: insets.top),
        view.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -insets.bottom),
    ])
}

/// Dynamic window canvas reacting live to Light/Dark appearance changes.
final class CanvasView: NSView {
    var color: NSColor = .windowBackgroundColor { didSet { needsDisplay = true } }

    convenience init(color: NSColor) {
        self.init(frame: .zero)
        self.color = color
    }
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = color.cgColor
        }
    }
}

/// True macOS 26+ Liquid Glass (`NSGlassEffectView`) for floating chrome, falling back to `NSVisualEffectView`.
final class GlassChromeView: NSView {
    let contentContainer = NSView()

    init(cornerRadius: CGFloat = 18, tint: NSColor? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        // NSGlassEffectView and borderShape need the macOS 26 SDK (AppKit 2600+); older SDKs build the fallback only.
        var usedGlass = false
        #if canImport(AppKit, _version: 2600)
        if #available(macOS 26.0, *) {
            usedGlass = true
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = cornerRadius
            glass.tintColor = tint
            glass.translatesAutoresizingMaskIntoConstraints = false
            glass.contentView = contentContainer
            addSubview(glass)
            pin(glass, to: self)
        }
        #endif
        if !usedGlass {
            let blur = NSVisualEffectView()
            blur.material = .hudWindow
            blur.blendingMode = .withinWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.cornerRadius = cornerRadius
            blur.layer?.cornerCurve = .continuous
            blur.layer?.masksToBounds = true
            blur.layer?.borderWidth = 0.5
            blur.layer?.borderColor = NSColor.separatorColor.cgColor
            blur.translatesAutoresizingMaskIntoConstraints = false
            addSubview(blur)
            blur.addSubview(contentContainer)
            pin(blur, to: self)
            pin(contentContainer, to: blur)
        }
    }
    required init?(coder: NSCoder) { fatalError() }
}

/// Continuous-corner rounded surface adapting to Light/Dark mode.
class CardView: NSView {
    var fill: NSColor = .groupFill { didSet { needsDisplay = true } }
    var border: NSColor = .clear { didSet { needsDisplay = true } }
    var borderWidth: CGFloat = 0.5 { didSet { needsDisplay = true } }

    private let radius: CGFloat

    init(radius: CGFloat = 12) {
        self.radius = radius
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder: NSCoder) { fatalError() }

    /// A radius above half the height (pills) can leave the layer undrawn, so it is capped.
    override func layout() {
        super.layout()
        layer?.cornerRadius = min(radius, min(bounds.width, bounds.height) / 2)
    }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = fill.cgColor
            layer?.borderColor = border.cgColor
        }
        layer?.borderWidth = border == .clear ? 0 : borderWidth
    }
}

final class HairlineView: NSView {
    init() {
        super.init(frame: .zero)
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 1).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.separatorColor.cgColor
        }
    }
}

/// System Settings-style grouped list container with inset hairlines.
final class GroupedList: CardView {
    private let stack = NSStackView()

    init(rows: [NSView], separatorInset: CGFloat = 14) {
        super.init(radius: 12)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 0
        addSubview(stack)
        pin(stack, to: self, insets: NSEdgeInsets(top: 4, left: 0, bottom: 4, right: 0))
        for (index, row) in rows.enumerated() {
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            guard index < rows.count - 1 else { continue }
            let wrap = NSView()
            wrap.translatesAutoresizingMaskIntoConstraints = false
            let line = HairlineView()
            wrap.addSubview(line)
            NSLayoutConstraint.activate([
                line.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: separatorInset),
                line.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -14),
                line.topAnchor.constraint(equalTo: wrap.topAnchor),
                line.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            ])
            stack.addArrangedSubview(wrap)
            wrap.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }
}

func formRow(title: String, subtitle: String? = nil, value: NSView? = nil, control: NSView? = nil) -> NSView {
    let name = textLabel(title, font: Typo.body)
    var texts: [NSView] = [name]
    if let subtitle {
        let detail = textLabel(subtitle, font: Typo.smallCaption, color: .secondaryLabelColor, wraps: true)
        detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        texts.append(detail)
    }
    let textStack = NSStackView(views: texts)
    textStack.orientation = .vertical
    textStack.alignment = .leading
    textStack.spacing = 2
    textStack.setContentHuggingPriority(.defaultLow, for: .horizontal)
    textStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

    var views: [NSView] = [textStack]
    if let value {
        value.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        views.append(value)
    }
    if let control {
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.setContentCompressionResistancePriority(.required, for: .horizontal)
        views.append(control)
    }
    let row = NSStackView(views: views)
    row.orientation = .horizontal
    row.distribution = .fill
    row.alignment = .centerY
    row.spacing = 12
    let container = NSView()
    container.addSubview(row)
    pin(row, to: container, insets: NSEdgeInsets(top: 10, left: 14, bottom: 10, right: 14))
    container.heightAnchor.constraint(greaterThanOrEqualToConstant: 42).isActive = true
    return container
}

func statusLine(_ text: String, color: NSColor, extras: [String] = []) -> NSView {
    let dot = symbolView("circle.fill", pointSize: 7, color: color)
    let label = textLabel(text, font: Typo.style(.subheadline, .medium), color: .secondaryLabelColor)
    var views: [NSView] = [dot, label]
    for extra in extras {
        views.append(textLabel("·", font: Typo.caption, color: .tertiaryLabelColor))
        views.append(textLabel(extra, font: Typo.digits, color: .secondaryLabelColor))
    }
    let stack = NSStackView(views: views)
    stack.spacing = 5
    stack.setCustomSpacing(6, after: dot)
    stack.alignment = .centerY
    return stack
}

func badgePill(_ text: String, symbol: String? = nil, tint: NSColor = .controlAccentColor) -> NSView {
    let card = CardView(radius: 999)
    card.fill = tint.withAlphaComponent(0.14)
    card.border = tint.withAlphaComponent(0.28)
    card.borderWidth = 0.5
    var views: [NSView] = []
    if let symbol {
        views.append(symbolView(symbol, pointSize: 10.5, weight: .semibold, color: tint))
    }
    views.append(textLabel(text, font: .systemFont(ofSize: 11, weight: .semibold), color: tint))
    let row = NSStackView(views: views)
    row.orientation = .horizontal
    row.alignment = .centerY
    row.spacing = 5
    card.addSubview(row)
    pin(row, to: card, insets: NSEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
    return card
}

func metricTile(title: String, value: String, subtitle: String? = nil, tint: NSColor = .labelColor) -> NSView {
    let card = CardView(radius: 12)
    let t = textLabel(title, font: Typo.smallCaption, color: .secondaryLabelColor)
    let v = textLabel(value, font: Typo.metricValue, color: tint)
    var items: [NSView] = [t, v]
    if let subtitle {
        items.append(textLabel(subtitle, font: Typo.smallCaption, color: .tertiaryLabelColor))
    }
    let stack = NSStackView(views: items)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = 3
    card.addSubview(stack)
    pin(stack, to: card, insets: NSEdgeInsets(top: 10, left: 12, bottom: 10, right: 12))
    return card
}

func sectionHeader(_ title: String, subtitle: String? = nil) -> NSView {
    let h = textLabel(title, font: Typo.sectionTitle)
    var items: [NSView] = [h]
    if let subtitle {
        items.append(textLabel(subtitle, font: Typo.smallCaption, color: .secondaryLabelColor, wraps: true))
    }
    let s = NSStackView(views: items)
    s.orientation = .vertical
    s.alignment = .leading
    s.spacing = 2
    return s
}

func noticeView(symbol: String, tint: NSColor, title: String, text: String, trailing: NSView? = nil) -> NSView {
    let card = CardView(radius: 12)
    card.fill = tint.withAlphaComponent(0.09)
    card.border = tint.withAlphaComponent(0.25)
    let icon = symbolView(symbol, pointSize: 18, weight: .semibold, color: tint)
    icon.translatesAutoresizingMaskIntoConstraints = false
    icon.widthAnchor.constraint(equalToConstant: 24).isActive = true
    let heading = textLabel(title, font: Typo.bodyEmphasized)
    let detail = textLabel(text, font: Typo.smallCaption, color: .secondaryLabelColor, wraps: true)
    detail.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let texts = NSStackView(views: [heading, detail])
    texts.orientation = .vertical
    texts.alignment = .leading
    texts.spacing = 2
    texts.setContentHuggingPriority(.defaultLow, for: .horizontal)
    var views: [NSView] = [icon, texts]
    if let trailing {
        trailing.setContentHuggingPriority(.required, for: .horizontal)
        views.append(trailing)
    }
    let row = NSStackView(views: views)
    row.orientation = .horizontal
    row.alignment = .centerY
    row.spacing = 12
    card.addSubview(row)
    pin(row, to: card, insets: NSEdgeInsets(top: 11, left: 14, bottom: 11, right: 14))
    return card
}

func prominentButton(_ title: String, symbol: String? = nil, tint: NSColor = .controlAccentColor, action: @escaping () -> Void) -> NSButton {
    let button = ActionButton(title: title, action: action)
    button.bezelStyle = .push
    button.controlSize = .large
    button.bezelColor = tint
    if let symbol {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12.5, weight: .semibold))
        button.imagePosition = .imageLeading
    }
    #if canImport(AppKit, _version: 2600)
    if #available(macOS 26.0, *) { button.borderShape = .capsule }
    #endif
    button.setContentCompressionResistancePriority(.required, for: .horizontal)
    return button
}

func capsuleButton(_ title: String, symbol: String? = nil, size: NSControl.ControlSize = .regular, action: @escaping () -> Void) -> NSButton {
    let button = ActionButton(title: title, action: action)
    button.bezelStyle = .push
    button.controlSize = size
    if let symbol {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 11.5, weight: .medium))
        button.imagePosition = .imageLeading
    }
    #if canImport(AppKit, _version: 2600)
    if #available(macOS 26.0, *) { button.borderShape = .capsule }
    #endif
    button.setContentCompressionResistancePriority(.required, for: .horizontal)
    return button
}

/// Interactive hover/press card tile adapted from `virtual-67/Virtual`'s `TileButton`.
class TileButton: CardView {
    var onClick: (() -> Void)?
    var isSelectedTile = false { didSet { updateState() } }
    private var hovering = false
    private var pressed = false
    private var tracking: NSTrackingArea?

    override init(radius: CGFloat = 12) {
        super.init(radius: radius)
        fill = .groupFill
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) { hovering = true; updateState() }
    override func mouseExited(with event: NSEvent) { hovering = false; pressed = false; updateState() }
    override func mouseDown(with event: NSEvent) { pressed = true; updateState() }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        let wasPressed = pressed
        pressed = false
        updateState()
        if wasPressed && inside { onClick?() }
    }

    func updateState() {
        if isSelectedTile {
            fill = NSColor.controlAccentColor.withAlphaComponent(0.14)
            border = NSColor.controlAccentColor.withAlphaComponent(0.55)
            borderWidth = 1.0
        } else {
            fill = pressed ? .rowPressed : (hovering ? .rowHover : .groupFill)
            border = .clear
            borderWidth = 0.5
        }
    }
}

// MARK: - Closure-based native AppKit controls

final class ActionButton: NSButton {
    private var handler: () -> Void
    init(title: String, action: @escaping () -> Void) {
        self.handler = action
        super.init(frame: .zero)
        self.title = title
        self.target = self
        self.action = #selector(fired)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func fired() { handler() }
}

final class ActionSwitch: NSSwitch {
    private var handler: (Bool) -> Void
    init(isOn: Bool, onChange: @escaping (Bool) -> Void) {
        self.handler = onChange
        super.init(frame: .zero)
        self.state = isOn ? .on : .off
        self.controlSize = .small
        self.target = self
        self.action = #selector(changed)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { handler(state == .on) }
}

final class ActionPopUp: NSPopUpButton {
    private var handler: (Int) -> Void
    init(items: [String], selectedIndex: Int, onChange: @escaping (Int) -> Void) {
        self.handler = onChange
        super.init(frame: .zero, pullsDown: false)
        self.addItems(withTitles: items)
        if selectedIndex >= 0 && selectedIndex < items.count {
            self.selectItem(at: selectedIndex)
        }
        self.target = self
        self.action = #selector(changed)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { handler(indexOfSelectedItem) }
}

final class ActionSlider: NSSlider {
    private var handler: (Double) -> Void
    init(minValue: Double, maxValue: Double, value: Double, width: CGFloat = 180, onChange: @escaping (Double) -> Void) {
        self.handler = onChange
        super.init(frame: .zero)
        self.minValue = minValue
        self.maxValue = maxValue
        self.doubleValue = value
        self.isContinuous = true
        self.target = self
        self.action = #selector(changed)
        self.translatesAutoresizingMaskIntoConstraints = false
        self.widthAnchor.constraint(equalToConstant: width).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func changed() { handler(doubleValue) }
}

final class ActionTextField: NSTextField, NSTextFieldDelegate {
    private var handler: (String) -> Void
    init(text: String, placeholder: String, width: CGFloat? = nil, onChange: @escaping (String) -> Void) {
        self.handler = onChange
        super.init(frame: .zero)
        self.stringValue = text
        self.placeholderString = placeholder
        self.font = Typo.body
        self.delegate = self
        if let width {
            self.translatesAutoresizingMaskIntoConstraints = false
            self.widthAnchor.constraint(equalToConstant: width).isActive = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    func controlTextDidChange(_ obj: Notification) { handler(stringValue) }
    func controlTextDidEndEditing(_ obj: Notification) { handler(stringValue) }
}

/// Flipped document container for top-aligned NSScrollView content.
final class FlippedContentView: NSView {
    override var isFlipped: Bool { true }
}
