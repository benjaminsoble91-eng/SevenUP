import SwiftUI

struct InstallView: View {
    @EnvironmentObject var model: AppModel

    var doneCount: Int { model.steps.filter { $0.state == .done }.count }

    var body: some View {
        Screen(title: "Install", subtitle: "One-time setup for \(model.target.version). Every step that writes to the phone asks first.") {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("\(doneCount) of \(model.steps.count) steps").font(.headline)
                        Spacer()
                        Button(doneCount == model.steps.count ? "All done" : "Run next step", action: model.runNext)
                            .buttonStyle(.borderedProminent).tint(Theme.accent)
                            .disabled(model.busy || doneCount == model.steps.count)
                    }
                    ProgressView(value: Double(doneCount), total: Double(model.steps.count)).tint(Theme.accent)
                }
            }

            Card(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(model.steps.enumerated()), id: \.element.id) { index, step in
                        StepRow(number: index + 1, step: step)
                        if index < model.steps.count - 1 { Divider().padding(.leading, 56) }
                    }
                }
            }

            Card {
                Label("Requirements: iPhone 7 Global (A1660 · iPhone9,1) on a fresh, activated iOS 15.8.8 with no passcode. Your saved blobs are never touched.",
                      systemImage: "checklist")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

struct StepRow: View {
    @EnvironmentObject var model: AppModel
    let number: Int
    let step: InstallStep

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            badge.frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(step.title).fontWeight(.semibold)
                    if step.needsPhone { Pill(text: "Phone", color: Theme.accent) }
                }
                Text(step.detail).font(.callout).foregroundStyle(.secondary)
                if case .failed(let message) = step.state {
                    Text(message).font(.callout).foregroundStyle(Theme.bad)
                }
                Text("run.sh \(step.id)").font(.caption.monospaced()).foregroundStyle(.tertiary)
            }
            Spacer()
            if step.state != .done {
                Button(step.state == .pending ? "Run" : "Retry") { model.runStep(step) }
                    .disabled(model.busy)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    @ViewBuilder var badge: some View {
        switch step.state {
        case .pending:
            Text("\(number)").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                .frame(width: 26, height: 26).background(Circle().strokeBorder(.quaternary))
        case .running:
            ProgressView().controlSize(.small)
        case .done:
            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Theme.good)
        case .failed:
            Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(Theme.bad)
        }
    }
}
