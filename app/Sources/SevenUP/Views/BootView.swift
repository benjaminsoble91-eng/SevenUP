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
                            Text(model.busy ? "Booting…" : "Boot \(model.target.name)")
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
        HStack(alignment: .top, spacing: 12) {
            ForEach(PortTarget.all) { target in
                let selected = model.target == target
                Button { model.select(target) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(target.version).font(.headline)
                            Spacer(minLength: 6)
                            Pill(text: target.status.rawValue, color: Theme.color(target.status))
                        }
                        Text(target.kind).font(.subheadline).foregroundStyle(.primary.opacity(0.85))
                        Text(target.donor).font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(selected ? Theme.accent.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(selected ? Theme.accent : Color.secondary.opacity(0.2), lineWidth: selected ? 2 : 1))
                    .contentShape(RoundedRectangle(cornerRadius: 12))
                    .animation(.easeInOut(duration: 0.18), value: selected)
                }
                .buttonStyle(.plain)
                .help(target.note)
                .disabled(target.status == .planned || model.busy)
                .opacity(target.status == .planned ? 0.5 : 1)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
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
