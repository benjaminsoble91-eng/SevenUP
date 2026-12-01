import SwiftUI

/// Research → Apple apps: repair for phones whose built-in Apple apps (Tips, Stocks, Calendar…) are still the iOS 15
/// builds and crash. New installs stage the 16.1 builds automatically; this card is the one-time fix for older ones.
struct AppleAppsCard: View {
    @EnvironmentObject var model: AppModel
    @State private var showAlternative = false

    private var status: AppRepairStatus { model.appRepair }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                header
                if status.repaired { repairedBody } else { stepsBody }
                Divider()
                Label("Can't be fixed yet: \(AppRepairStatus.noBuild.joined(separator: ", ")). The iPad version of iOS 16.1 doesn't include them, so they keep their iOS 15 build.",
                      systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary)
                if !status.repaired { alternative }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.title2)
                .foregroundStyle(status.repaired ? Theme.good : Theme.accent)
                .frame(width: 44, height: 44)
                .background((status.repaired ? Theme.good : Theme.accent).opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Apple apps").font(.headline)
                    if status.repaired {
                        Pill(text: "Repaired", color: Theme.good)
                    } else if status.stagedAtInstall {
                        Pill(text: "Handled by install", color: Theme.good)
                    } else {
                        Pill(text: "Needs repair", color: Theme.warn)
                    }
                }
                Text(status.repaired
                     ? "The built-in Apple apps on this phone were swapped for their iOS 16.1 versions. Your app data was kept."
                     : status.stagedAtInstall
                     ? "This install staged the iOS 16.1 apps; the first boot installs them. Use the repair only if Tips, Stocks or Calendar still close right away."
                     : "Tips, Stocks, Calendar, Notes, Mail and others are still the iOS 15 versions on this phone and close as soon as they open. The repair swaps in the iOS 16.1 versions. Your app data stays.")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var stepsBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            step(1, "Boot the iOS 16.1 SSH ramdisk",
                 "Put the phone in DFU. The app boots the ramdisk as soon as it sees DFU.") {
                Button("Boot ramdisk") { model.bootTarget(id: "20B82-sshrd") }.disabled(model.busy)
            }
            step(2, "Repair",
                 "Replaces each app in its own slot. Every original is backed up on the phone, and put back by itself if a copy fails.") {
                Button("Repair Apple apps") { model.runMaintenance("install replace-apple-apps", title: "Repair Apple's apps") }
                    .buttonStyle(.borderedProminent).tint(Theme.accent)
                    .disabled(model.busy)
            }
            step(3, "Boot iOS 16.1 and try the apps",
                 "DFU again, then open Tips, Stocks and Calendar. It worked if they stay open.") {
                Button("Boot iOS 16.1") { model.bootTarget(id: "20B82") }.disabled(model.busy)
            }
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.seal").foregroundStyle(Theme.good)
                Text("Success in the Log: a green line \"… Apple apps replaced\". A red line means nothing was changed (the originals are back).")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var repairedBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.good)
                Text("\(status.replaced.count) apps replaced\(status.at.map { " on " + $0.formatted(date: .abbreviated, time: .shortened) } ?? "")")
                    .font(.callout.weight(.semibold))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(status.replaced, id: \.self) { bundle in
                    Text(AppRepairStatus.name(bundle))
                        .font(.caption)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.good.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                }
            }
            Text("Originals are kept on the phone in /private/var/root/sevenup-app-backups. If an app still closes, tell Claude which one.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var alternative: some View {
        DisclosureGroup(isExpanded: $showAlternative) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Only if the phone has no passcode: with iOS 16.1 booted and unlocked, this stages the apps and lets iOS install them at the next reboot, like a real update. With a passcode it doesn't work (iOS installs them before the phone is unlocked).")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Update method (no passcode)") { model.runMaintenance("system-apps", title: "Stage Apple apps for update") }
                    .disabled(model.busy)
            }
            .padding(.top, 6)
        } label: {
            Text("Other way: update method").font(.caption.weight(.medium))
        }
    }

    private func step<Action: View>(_ number: Int, _ title: String, _ detail: String,
                                    @ViewBuilder action: () -> Action) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.callout.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Theme.accent, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            action()
        }
    }
}
