import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var target: PortTarget = PortTarget.all[0]
    @Published var device: DeviceState = .none
    @Published var steps: [InstallStep] = InstallStep.pipeline
    @Published var extras: [Extra] = Extra.all
    @Published var survey: [SurveyRow] = []
    @Published var kernel: (ported: Int, total: Int) = (0, 0)
    @Published var log: [LogLine] = []
    @Published var busy = false
    @Published var alert: String?
    @Published var prompt: EnginePrompt?
    private var promptReply: CheckedContinuation<String?, Never>?

    let backend: SevenUPBackend
    private var polling: Task<Void, Never>?

    init(backend: SevenUPBackend = AppModel.defaultBackend()) {
        self.backend = backend
        (backend as? RunShBackend)?.prompter = { [weak self] prompt in await self?.ask(prompt) }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshDevice()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        Task { await refreshTarget() }
    }

    var isMock: Bool { backend is MockBackend }

    /// The real engine when a SevenUP checkout is found (and SEVENUP_MOCK is unset); otherwise the UI preview.
    nonisolated static func defaultBackend() -> SevenUPBackend {
        if ProcessInfo.processInfo.environment["SEVENUP_MOCK"] == nil, let root = EngineLocator.root() {
            return RunShBackend(root: root)
        }
        return MockBackend()
    }

    /// Shows the engine's question in a sheet and waits for the user's answer. Never answered automatically.
    func ask(_ prompt: EnginePrompt) async -> String? {
        await withCheckedContinuation { continuation in
            promptReply?.resume(returning: nil)
            promptReply = continuation
            self.prompt = prompt
        }
    }

    func answer(_ text: String?) {
        prompt = nil
        promptReply?.resume(returning: text)
        promptReply = nil
    }

    func refreshDevice() async {
        // Never poll USB while the engine works: an irecovery query during checkm8 or an upload can break it.
        guard !busy else { return }
        let state = await backend.deviceState()
        if state != device { device = state }
    }

    func refreshTarget() async {
        kernel = await backend.kernelProgress(target: target)
        await refreshProgress()
        survey = (try? await backend.survey(target: target)) ?? []
    }

    /// Marks install steps from what the engine has recorded, so the list reflects real progress.
    func refreshProgress() async {
        let done = await backend.completedStages(target: target)
        for index in steps.indices {
            let ran = done[steps[index].stage]
            steps[index].lastRun = ran
            if steps[index].state == .running { continue }
            if case .failed = steps[index].state { continue }
            steps[index].state = (ran != nil && !steps[index].repeatable) ? .done : .pending
        }
        let installed = await backend.installedExtras(target: target)
        for index in extras.indices { extras[index].enabled = installed.contains(extras[index].id) }
    }

    func select(_ target: PortTarget) {
        guard target != self.target else { return }
        self.target = target
        steps = InstallStep.pipeline
        append("Switched to \(target.name)", .info)
        Task { await refreshTarget() }
    }

    func append(_ text: String, _ tone: LogLine.Tone) {
        log.append(LogLine(text: text, tone: tone))
    }

    private func perform(_ work: @MainActor @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            do { try await work() } catch {
                append(error.localizedDescription, .error)
                alert = error.localizedDescription
            }
            busy = false
            await refreshDevice()
            await refreshProgress()
        }
    }

    func boot() {
        perform { [self] in
            try await backend.boot(target: target) { line in Task { @MainActor in self.log.append(line) } }
        }
    }

    func runStep(_ step: InstallStep) {
        guard let index = steps.firstIndex(where: { $0.id == step.id }) else { return }
        perform { [self] in
            steps[index].state = .running
            do {
                try await backend.run(step: step, target: target) { line in Task { @MainActor in self.log.append(line) } }
                steps[index].state = steps[index].repeatable ? .pending : .done
            } catch {
                steps[index].state = .failed(error.localizedDescription)
                throw error
            }
        }
    }

    /// The first step still to do: not done, and (for boots) never run.
    var nextStep: InstallStep? {
        steps.first { $0.repeatable ? $0.lastRun == nil : $0.state != .done }
    }

    /// Runs the next step only. Device-writing steps always need a click.
    func runNext() {
        if let next = nextStep { runStep(next) }
    }

    func toggle(_ extra: Extra) {
        guard let index = extras.firstIndex(where: { $0.id == extra.id }) else { return }
        let enable = !extras[index].enabled
        perform { [self] in
            try await backend.setExtra(extras[index], enabled: enable, target: target) { line in
                Task { @MainActor in self.log.append(line) }
            }
            extras[index].enabled = enable
        }
    }

    func runSurvey() {
        perform { [self] in
            append("./run.sh --target \(target.id) survey", .info)
            survey = try await backend.survey(target: target)
            append("Survey finished.", .success)
        }
    }

    func demoCycleDevice() {
        (backend as? MockBackend)?.cycleDeviceForDemo()
        Task { await refreshDevice() }
    }
}
