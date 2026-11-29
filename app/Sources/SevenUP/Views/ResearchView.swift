import SwiftUI

struct ResearchView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Screen(title: "Research", subtitle: "Porting progress for \(model.target.version) (\(model.target.id)).") {
            HStack(spacing: 12) {
                stat("Kernel stages", "\(model.kernel.ported)/\(model.kernel.total)",
                     model.kernel.ported == model.kernel.total ? Theme.good : Theme.warn)
                stat("Transplants surveyed", "\(model.survey.filter { $0.verdict != .unknown }.count)/\(model.survey.count)", Theme.accent)
                stat("Donor", model.target.donor, .secondary)
            }

            Card(padding: 0) {
                VStack(spacing: 0) {
                    HStack {
                        Text("Driver transplants").font(.headline)
                        Spacer()
                        Button("Run survey", action: model.runSurvey).disabled(model.busy)
                    }
                    .padding(16)
                    Divider()
                    ForEach(model.survey) { row in
                        HStack {
                            Text(row.stage).font(.callout.monospaced()).frame(width: 44, alignment: .leading)
                            Text(row.driver).fontWeight(.medium)
                            Image(systemName: "arrow.right").font(.caption).foregroundStyle(.tertiary)
                            Text(row.slot).foregroundStyle(.secondary)
                            Spacer()
                            Pill(text: row.verdict.rawValue, color: color(row.verdict))
                        }
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        Divider().padding(.leading, 16)
                    }
                }
            }

            Card {
                Label("Survey reads the iPad kernel and checks whether each iPhone driver can still be transplanted. Results come from work/targets/\(model.target.id)/survey.json once wired up.",
                      systemImage: "magnifyingglass")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    func stat(_ title: String, _ value: String, _ color: Color) -> some View {
        Card(padding: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.title3.weight(.semibold)).foregroundStyle(color).lineLimit(1)
            }
        }
    }

    func color(_ verdict: SurveyRow.Verdict) -> Color {
        switch verdict {
        case .portable, .native: return Theme.good
        case .newSlot: return Theme.warn
        case .blocked: return Theme.bad
        case .unknown: return .secondary
        }
    }
}
