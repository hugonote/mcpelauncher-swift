import AppKit
import SwiftUI

struct ToggleRow: View {
    var title: String
    var subtitle: String
    var systemImage: String
    @Binding var isOn: Bool

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, subtitleLineLimit: nil) {
            SettingsRowSymbol(systemImage: systemImage)
        } trailing: {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }
}

struct MenuPickerRow: View {
    struct Option: Identifiable {
        var title: String
        var value: Int

        var id: Int {
            value
        }
    }

    var title: String
    var subtitle: String
    var systemImage: String
    @Binding var selection: Int
    var options: [Option]
    var isDisabled = false

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, systemImage: systemImage) {
            Picker(title, selection: $selection) {
                ForEach(options) { option in
                    Text(option.title)
                        .tag(option.value)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
            .disabled(isDisabled)
        }
    }
}

struct DeleteRow: View {
    var title: String
    var subtitle: String
    var systemImage: String
    var isWorking: Bool
    var isComplete: Bool
    var isDisabled: Bool
    var actionTitle: String?
    var action: () -> Void

    var body: some View {
        SettingsRow(title: title, subtitle: subtitle, systemImage: systemImage) {
            BorderlessButton(title: actionTitle ?? title, role: .destructive, action: action) {
                ZStack {
                    ProgressView()
                        .controlSize(.small)
                        .opacity(isWorking ? 1 : 0)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .opacity(isComplete && !isWorking ? 1 : 0)
                        .accessibilityHidden(true)
                    Image(systemName: "trash")
                        .foregroundStyle(.secondary)
                        .opacity(!isWorking && !isComplete ? 1 : 0)
                        .accessibilityHidden(true)
                }
                .frame(width: 18, height: 18)
                .animation(.easeInOut(duration: 0.18), value: isWorking)
                .animation(.easeInOut(duration: 0.18), value: isComplete)
            }
            .disabled(isDisabled)
        }
    }
}

struct SettingsSection<Accessory: View, Content: View>: View {
    var title: String
    @ViewBuilder var accessory: Accessory
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                accessory
            }

            VStack(spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 8))
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

extension SettingsSection where Accessory == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, accessory: { EmptyView() }, content: content)
    }
}

private let toolbarBackgroundGap: CGFloat = 1

struct SettingsScrollPane<Content: View>: View {
    @ViewBuilder var content: Content

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        let maxHeight = max(280, (NSScreen.main?.visibleFrame.height ?? 800) - 110)
        let paneHeight = min(max(contentHeight, 1), maxHeight)
        ScrollView {
            content
                .padding(16)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    contentHeight = height
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 350, height: paneHeight)
        .padding(.top, toolbarBackgroundGap)
        .background(SettingsWindowFitter(paneHeight: paneHeight + toolbarBackgroundGap))
    }
}

private struct SettingsWindowFitter: NSViewRepresentable {
    var paneHeight: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> NSView {
        NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {
        let coordinator = context.coordinator
        coordinator.paneHeight = paneHeight
        DispatchQueue.main.async { [weak view] in
            guard coordinator.paneHeight > 1 + toolbarBackgroundGap,
                  let view,
                  let window = view.window,
                  !view.isHiddenOrHasHiddenAncestor else {
                return
            }
            let delta = coordinator.paneHeight - window.contentLayoutRect.height
            guard abs(delta) > 0.5 else {
                return
            }
            var frame = window.frame
            frame.origin.y -= delta
            frame.size.height += delta
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.2
                window.animator().setFrame(frame, display: true)
            }
        }
    }

    @MainActor
    final class Coordinator {
        var paneHeight: CGFloat = 0
    }
}

struct SettingsRow<Icon: View, Trailing: View>: View {
    var title: String
    var subtitle: String
    var subtitleStyle: HierarchicalShapeStyle = .secondary
    var subtitleLineLimit: Int? = 2
    var warning: String?
    @ViewBuilder var icon: Icon
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            icon
                .frame(width: 22)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(subtitleStyle)
                    .lineLimit(subtitleLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
                if let warning {
                    Text(warning)
                        .font(.caption)
                        .lineLimit(2)
                }
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 12)

            trailing
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
    }
}

extension SettingsRow where Icon == SettingsRowSymbol {
    init(
        title: String,
        subtitle: String,
        systemImage: String,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            icon: { SettingsRowSymbol(systemImage: systemImage) },
            trailing: trailing
        )
    }
}

struct SettingsRowSymbol: View {
    var systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.title3)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

struct SettingsRowImage: View {
    var url: URL?
    var systemImage: String

    var body: some View {
        if let url, let image = NSImage(contentsOf: url) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 22, height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .accessibilityHidden(true)
        } else {
            SettingsRowSymbol(systemImage: systemImage)
        }
    }
}

struct BorderlessButton<Label: View>: View {
    var title: String
    var role: ButtonRole?
    var action: () -> Void
    @ViewBuilder var label: Label

    var body: some View {
        button(label)
            .hidden()
            .overlay {
                button(label.minimumHitSize())
                    .fixedSize()
                    .labeledHelp(title)
            }
    }

    private func button(_ label: some View) -> some View {
        Button(role: role, action: action) { label }
            .buttonStyle(.borderless)
    }
}

extension BorderlessButton where Label == Image {
    init(_ title: String, systemImage: String, action: @escaping () -> Void) {
        self.init(title: title, action: action) { Image(systemName: systemImage) }
    }
}

struct SettingsActionsMenu<Content: View>: View {
    var title: String
    var help: String
    @ViewBuilder var content: Content

    var body: some View {
        Menu {
            content
        } label: {
            Label(title, systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
                .minimumHitSize()
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(help)
    }
}

struct SettingsFolderButton: View {
    var title: String
    var url: URL

    var body: some View {
        BorderlessButton(title, systemImage: "folder") {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            NSWorkspace.shared.open(url)
        }
    }
}

struct DividedForEach<Item: Identifiable, Row: View>: View {
    var items: [Item]
    @ViewBuilder var row: (Item) -> Row

    var body: some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            if index > 0 {
                Divider()
            }
            row(item)
        }
    }
}

struct SettingsEmptyRow: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 14)
    }
}

extension View {
    func minimumHitSize() -> some View {
        frame(minWidth: 20, minHeight: 20)
    }

    func labeledHelp(_ title: String) -> some View {
        help(title)
            .accessibilityLabel(title)
    }

    func dismissesOnEscape(_ dismiss: DismissAction) -> some View {
        onExitCommand {
            dismiss()
        }
        .background(
            Button("", action: { dismiss() })
                .keyboardShortcut(.cancelAction)
                .opacity(0)
                .accessibilityHidden(true)
        )
    }
}

@MainActor
func isPresenting<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
    Binding(
        get: { value.wrappedValue != nil },
        set: { if !$0 { value.wrappedValue = nil } }
    )
}

enum SettingsFormat {
    static func bytes(_ count: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: count, countStyle: .file)
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
