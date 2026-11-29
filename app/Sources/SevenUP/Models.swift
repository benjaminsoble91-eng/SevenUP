import Foundation

/// A SevenUP port target. Mirrors profiles/targets/<build>/ in the Python engine.
struct PortTarget: Identifiable, Hashable {
    let id: String          // build, passed as --target
    let version: String
    let donor: String
    let status: Status

    enum Status: String {
        case working = "Working"
        case research = "Research"
        case planned = "Planned"
    }

    static let all: [PortTarget] = [
        PortTarget(id: "20B82", version: "iOS 16.1", donor: "iPad 6 (iPad7,5)", status: .working),
        PortTarget(id: "21A329", version: "iOS 17.0", donor: "iPad 6 (iPad7,5)", status: .research),
        PortTarget(id: "18", version: "iOS 18", donor: "iPad 7 (iPad7,11)", status: .planned),
    ]
}

/// What the Mac can currently see over USB.
enum DeviceState: Equatable {
    case none
    case normal(name: String, version: String)
    case recovery
    case dfu
    case booting(step: String)

    var title: String {
        switch self {
        case .none: return "No iPhone connected"
        case .normal(let name, _): return name
        case .recovery: return "Recovery mode"
        case .dfu: return "DFU mode — ready"
        case .booting: return "Booting…"
        }
    }

    var detail: String {
        switch self {
        case .none: return "Plug in your iPhone 7 (A1660 · iPhone9,1)"
        case .normal(_, let version): return "Running \(version) · put it in DFU to boot"
        case .recovery: return "Enter DFU mode to continue"
        case .dfu: return "checkm8-ready · iPhone9,1 / D10AP"
        case .booting(let step): return step
        }
    }

    var symbol: String {
        switch self {
        case .none: return "iphone.slash"
        case .normal: return "iphone"
        case .recovery: return "exclamationmark.triangle"
        case .dfu: return "bolt.horizontal.circle"
        case .booting: return "arrow.triangle.2.circlepath"
        }
    }

    var isReady: Bool { self == .dfu }
}

/// One step of the install pipeline (WORKFLOW.md order).
struct InstallStep: Identifiable, Hashable {
    let id: String              // run.sh command it maps to
    let title: String
    let detail: String
    let needsPhone: Bool
    var state: StepState = .pending

    enum StepState: Hashable {
        case pending, running, done
        case failed(String)
    }
}

extension InstallStep {
    static let pipeline: [InstallStep] = [
        InstallStep(id: "start", title: "Check prerequisites", detail: "Confirm iPhone9,1, fresh 15.8.8, activated, no passcode", needsPhone: false),
        InstallStep(id: "prepare", title: "Prepare firmware", detail: "Verify and extract the pinned IPSWs", needsPhone: false),
        InstallStep(id: "kernel-build", title: "Build kernel", detail: "Rebuild the ported kernel stage by stage", needsPhone: false),
        InstallStep(id: "boot bootstrap", title: "Boot bootstrap ramdisk", detail: "15.6 SSH ramdisk over DFU", needsPhone: true),
        InstallStep(id: "capture", title: "Capture device files", detail: "SEP, ticket and D10 hardware resources", needsPhone: true),
        InstallStep(id: "boot ios16-sshrd", title: "Boot installer ramdisk", detail: "Target SSH ramdisk with D10 bootloaders", needsPhone: true),
        InstallStep(id: "prepare-install", title: "Prepare system image", detail: "Root filesystem, Cryptexes and patches", needsPhone: false),
        InstallStep(id: "install", title: "Install to disk1s8", detail: "Writes the new system volume", needsPhone: true),
        InstallStep(id: "install finalize", title: "Finalize", detail: "Preboot and kernelcache backups", needsPhone: true),
        InstallStep(id: "boot ios16", title: "First boot", detail: "Complete Setup Assistant with no passcode", needsPhone: true),
    ]
}

/// Optional, reversible add-ons. Each installs with backups and can be removed.
struct Extra: Identifiable, Hashable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    var available: Bool
    var enabled: Bool = false
}

extension Extra {
    static let all: [Extra] = [
        Extra(id: "assistive-touch", title: "AssistiveTouch", detail: "Floating Home button while the physical one isn't working.", symbol: "circle.circle", available: true),
        Extra(id: "trollstore", title: "TrollStore helper", detail: "Persistence helper installed into Tips. Original kept as Tips.bak.", symbol: "shippingbox", available: true),
        Extra(id: "jailbreak", title: "Jailbreak (palera1n-style)", detail: "Rootful Procursus bootstrap, Sileo and ElleKit on the port's system volume. Backed up first; uninstall removes it.", symbol: "lock.open", available: false),
        Extra(id: "home-button", title: "Home button fix", detail: "Experimental. Modifies system files with full backups; uninstall restores them.", symbol: "button.programmable", available: false),
        Extra(id: "ssh", title: "Full-system SSH", detail: "Keep root SSH over USB enabled after install.", symbol: "terminal", available: true),
    ]
}

/// One transplant row from `run.sh survey` (survey.json).
struct SurveyRow: Identifiable, Hashable {
    var id: String { stage }
    let stage: String
    let driver: String
    let slot: String
    let verdict: Verdict

    enum Verdict: String {
        case portable = "Portable"
        case native = "Native"
        case newSlot = "New slot"
        case blocked = "Blocked"
        case unknown = "Not surveyed"
    }
}

struct LogLine: Identifiable, Hashable {
    let id = UUID()
    let date = Date()
    let text: String
    let tone: Tone

    enum Tone { case info, success, warning, error }
}
