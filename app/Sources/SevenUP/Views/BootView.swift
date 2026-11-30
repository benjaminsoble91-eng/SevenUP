import SwiftUI

struct BootView: View {
    @EnvironmentObject var model: AppModel
    var openDFUGuide: () -> Void

    var body: some View {
        Screen(title: "Boot", subtitle: "Tethered boot after every restart or dead battery.") {
            DeviceCard()
            TargetPicker()

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: model.boot) {
                        HStack {
                            if model.busy { ProgressView().controlSize(.small).tint(.white) }
                            Text(model.busy ? "Booting…" : "Boot \(model.target.version)")
                                .font(.title3.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .controlSize(.large)
                    .disabled(!model.device.isReady || model.busy || model.target.status == .planned)

                    if !model.device.isReady {
                        HStack {
                            Image(systemName: "info.circle")
                            Text("Put the iPhone in DFU mode first.")
                            Spacer()
                            Button("Open DFU guide", action: openDFUGuide)
                        }
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    } else if model.target.status == .planned {
                        Label("\(model.target.version) doesn't boot yet. It's still being ported.", systemImage: "wrench.and.screwdriver")
                            .font(.callout).foregroundStyle(Theme.warn)
                    } else if model.target.status == .research {
                        Label("Research boot: \(model.target.note)", systemImage: "flask")
                            .font(.callout).foregroundStyle(Theme.warn)
                    }
                }
            }

            RecentLog(limit: 6)
        }
    }
}

struct DeviceCard: View {
    @EnvironmentObject var model: AppModel

    var tint: Color {
        switch model.device {
        case .dfu: return Theme.good
        case .booting: return Theme.accent
        case .none: return .secondary
        default: return Theme.warn
        }
    }

    var body: some View {
        Card {
            HStack(spacing: 16) {
                Image(systemName: model.device.symbol)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 54, height: 54)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                    .symbolEffect(.pulse, isActive: model.device == .none)
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.device.title).font(.title3.weight(.semibold))
                    Text(model.device.detail).foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }
}

struct TargetPicker: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            ForEach(PortTarget.all) { target in
                Button { model.select(target) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(target.version).font(.headline)
                            Spacer()
                            Pill(text: target.status.rawValue, color: Theme.color(target.status))
                        }
                        Text(target.donor).font(.caption).foregroundStyle(.secondary)
                        Text(target.id).font(.caption.monospaced()).foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(model.target == target ? Theme.accent : Color.secondary.opacity(0.2),
                                      lineWidth: model.target == target ? 2 : 1))
                }
                .buttonStyle(.plain)
                .disabled(target.status == .planned || model.busy)
                .opacity(target.status == .planned ? 0.5 : 1)
            }
        }
    }
}

struct RecentLog: View {
    @EnvironmentObject var model: AppModel
    var limit: Int

    var body: some View {
        if !model.log.isEmpty {
            Card(padding: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(model.log.suffix(limit)) { line in
                        Text(line.text)
                            .font(.callout.monospaced())
                            .foregroundStyle(Theme.color(line.tone))
                    }
                }
            }
        }
    }
}
