import SwiftUI

/// The engine is asking something. Typed confirmations are typed here by the user, exactly; the app never fills them.
struct PromptSheet: View {
    @EnvironmentObject var model: AppModel
    let prompt: EnginePrompt
    @State private var typed = ""

    private var phrase: String? {
        if case .phrase(let p) = prompt.kind { return p }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(phrase == nil ? "The engine has a question" : "Confirm this action", systemImage: "exclamationmark.shield")
                .font(.title2.weight(.semibold))
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(prompt.context.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.callout.monospaced()).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 180)
            Text(prompt.question).font(.headline)
            if let phrase {
                Text("Type **\(phrase)** exactly to go ahead.").font(.callout)
                TextField(phrase, text: $typed)
                    .textFieldStyle(.roundedBorder)
                    .font(.body.monospaced())
                    .onSubmit { if typed == phrase { model.answer(typed) } }
                HStack {
                    Button("Cancel", role: .cancel) { model.answer(nil) }
                    Spacer()
                    Button("Confirm") { model.answer(typed) }
                        .buttonStyle(.borderedProminent)
                        .disabled(typed != phrase)
                }
            } else {
                HStack {
                    Button("Cancel", role: .cancel) { model.answer(nil) }
                    Spacer()
                    Button("No") { model.answer("n") }
                    Button("Yes") { model.answer("y") }.buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(22)
        .frame(width: 520)
        .interactiveDismissDisabled()
    }
}
