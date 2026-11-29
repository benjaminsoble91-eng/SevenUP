import Foundation

/// Everything the UI needs from the Python engine. Today `MockBackend` fakes it;
/// wiring the app means writing `RunShBackend`, which runs
/// `./run.sh --target <build> <command>` and parses its output and `work/` JSON.
protocol SevenUPBackend {
    func deviceState() async -> DeviceState
    func boot(target: PortTarget, log: @escaping (LogLine) -> Void) async throws
    func run(step: InstallStep, target: PortTarget, log: @escaping (LogLine) -> Void) async throws
    func setExtra(_ extra: Extra, enabled: Bool, target: PortTarget, log: @escaping (LogLine) -> Void) async throws
    func survey(target: PortTarget) async throws -> [SurveyRow]
    func kernelProgress(target: PortTarget) async -> (ported: Int, total: Int)
}

struct BackendError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Fake engine with realistic timings so every screen can be built and tested
/// before the real port works. Nothing here touches USB or the phone.
final class MockBackend: SevenUPBackend {
    private var fakeDevice: DeviceState = .normal(name: "iPhone 6s Plus", version: "iOS 15.8.8")

    func cycleDeviceForDemo() {
        switch fakeDevice {
        case .none: fakeDevice = .normal(name: "iPhone 6s Plus", version: "iOS 15.8.8")
        case .normal: fakeDevice = .dfu
        case .dfu, .recovery, .booting: fakeDevice = .none
        }
    }

    func deviceState() async -> DeviceState { fakeDevice }

    func boot(target: PortTarget, log: @escaping (LogLine) -> Void) async throws {
        guard fakeDevice == .dfu else { throw BackendError(message: "The iPhone isn't in DFU mode yet.") }
        if target.status == .planned {
            throw BackendError(message: "\(target.version) doesn't boot yet — it's still being ported.")
        }
        let steps = ["Running checkm8 (gaster pwn)", "Sending iBSS", "Sending iBEC", "Sending DeviceTree",
                     "Sending TrustCache", "Sending SEP", "Sending kernelcache", "bootx"]
        for step in steps {
            fakeDevice = .booting(step: step)
            log(LogLine(text: step, tone: .info))
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        fakeDevice = .normal(name: "iPhone 6s Plus", version: target.version)
        log(LogLine(text: "Handed off to \(target.version). Watch the phone for the Apple logo.", tone: .success))
    }

    func run(step: InstallStep, target: PortTarget, log: @escaping (LogLine) -> Void) async throws {
        log(LogLine(text: "./run.sh --target \(target.id) \(step.id)", tone: .info))
        try await Task.sleep(nanoseconds: 900_000_000)
        if target.status == .research && step.id == "kernel-build" {
            log(LogLine(text: "No kernel stages are defined for the 6s Plus yet.", tone: .warning))
            throw BackendError(message: "The 6s Plus kernel recipe hasn't been designed yet. Run the survey first.")
        }
        log(LogLine(text: "\(step.title) finished.", tone: .success))
    }

    func setExtra(_ extra: Extra, enabled: Bool, target: PortTarget, log: @escaping (LogLine) -> Void) async throws {
        guard extra.available else { throw BackendError(message: "\(extra.title) isn't available yet.") }
        try await Task.sleep(nanoseconds: 600_000_000)
        log(LogLine(text: "\(extra.title) \(enabled ? "installed (backups kept)" : "removed (originals restored)").",
                    tone: .success))
    }

    func survey(target: PortTarget) async throws -> [SurveyRow] {
        try await Task.sleep(nanoseconds: 700_000_000)
        // The 6s Plus recipe doesn't exist yet: the survey's driver diff will list the
        // phone-only A9 drivers to transplant. Until it runs on the Mac there's nothing to show.
        return []
    }

    func kernelProgress(target: PortTarget) async -> (ported: Int, total: Int) {
        target.status == .working ? (1, 1) : (0, 0)
    }
}
