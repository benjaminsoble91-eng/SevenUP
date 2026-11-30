import SwiftUI

/// The engine is asking something. One clear dialog with named buttons; clicking the action button sends the
/// engine's confirmation phrase for the user. Destructive actions get a red button.
struct PromptSheet: View {
    @EnvironmentObject var model: AppModel
    let prompt: EnginePrompt

    private var phrase: String? {
        if case .phrase(let p) = prompt.kind { return p }
        return nil
    }

    /// The engine's own sentence about this action (the line just before the prompt), shown as the question.
    private var summary: String {
        prompt.context.last(where: { !$0.hasPrefix("Type") && !$0.trimmingCharacters(in: .whitespaces).isEmpty })
            ?? prompt.question
    }

    private var details: [String] {
        Array(prompt.context.dropLast().suffix(6)).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        let action = phrase.map(ConfirmAction.init(phrase:))
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: action?.destructive == true ? "exclamationmark.triangle.fill" : "questionmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(action?.destructive == true ? Color.red : Theme.accent)
                Text(action?.title ?? "Quick question").font(.title2.weight(.semibold))
            }
            Text(summary).font(.body)
            if !details.isEmpty {
                DisclosureGroup("Details") {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(details.enumerated()), id: \.offset) { _, line in
                            Text(line).font(.callout.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .font(.callout)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { model.answer(nil) }
                    .keyboardShortcut(.cancelAction)
                if let phrase, let action {
                    Button(action.button, role: action.destructive ? .destructive : nil) { model.answer(phrase) }
                        .buttonStyle(.borderedProminent)
                        .tint(action.destructive ? .red : Theme.accent)
                        .keyboardShortcut(action.destructive ? nil : .defaultAction)
                } else {
                    Button("No") { model.answer("n") }
                    Button("Yes") { model.answer("y") }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 480)
        .interactiveDismissDisabled()
    }
}

/// Friendly names for the engine's confirmation phrases. Unknown phrases still work (generic "Continue").
struct ConfirmAction {
    let title: String
    let button: String
    let destructive: Bool

    init(phrase: String) {
        switch phrase {
        case "BOOT IOS16": (title, button, destructive) = ("Boot iOS 16.1", "Boot", false)
        case "BOOT IOS16 RAMDISK": (title, button, destructive) = ("Boot the iOS 16.1 ramdisk", "Boot", false)
        case "BOOT STOCK RAMDISK": (title, button, destructive) = ("Boot the stock ramdisk", "Boot", false)
        case "BOOT RAMDISK": (title, button, destructive) = ("Boot the ramdisk", "Boot", false)
        case "CAPTURE STOCK SEP": (title, button, destructive) = ("Capture device files", "Capture", false)
        case "MOUNT FILESYSTEMS": (title, button, destructive) = ("Mount the phone's volumes", "Mount", false)
        case "INSTALL DISK1S8": (title, button, destructive) = ("Install iOS 16.1", "Install", true)
        case "DELETE STOCK SYSTEM DISK1S1": (title, button, destructive) = ("Delete the stock iOS 15 system", "Delete", true)
        case "ACTIVATED", "NO PASSCODE", "NO IMPORTANT DATA", "RESTORE READY", "I ACCEPT", "iPhone8,2", "15.8.8":
            (title, button, destructive) = ("Confirm", "Yes, that's right", false)
        default:
            let destructive = phrase.hasPrefix("DELETE") || phrase.hasPrefix("ERASE") || phrase.hasPrefix("INSTALL")
            (title, button) = (phrase.capitalized, destructive ? "Do it" : "Continue")
            self.destructive = destructive
        }
    }
}
