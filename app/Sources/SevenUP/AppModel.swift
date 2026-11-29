import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var target: PortTarget = PortTarget.all[0]
    @Published var device: DeviceState = .none
    @Published var steps: [InstallStep] = InstallStep.pipeline
    @Published var extras: [Extra] = Extra.all
    @Published var survey: [SurveyRow] = []
    @Published var kernel: (ported: Int, total: Int) = (0, 28)
    @Published var log: [LogLine] = []
    @Published var busy = false
    @Published var alert: String?

    let backend: SevenUPBackend
    private var polling: Task<Void, Never>?

    init(backend: SevenUPBackend = MockBackend()) {
        self.backend = backend
        polling = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshDevice()
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        Task { await refreshTarget() }
    }

    var isMock: Bool { backend is MockBackend }

    func refreshDevice() async {
        let state = await backend.deviceState()
        if state != device { device = state }
    }

    func refreshTarget() async {
        kernel = await backend.kernelProgress(target: target)
        survey = (try? await backend.survey(target: target)) ?? []
    }

    func select(_ target: PortTarget) {
        guard target != self.target else { return }
        self.target = target
        steps = InstallStep.pipeline
        append("Switched to \(target.version) (\(target.id))", .info)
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
                steps[index].state = .done
            } catch {
                steps[index].state = .failed(error.localizedDescription)
                throw error
            }
        }
    }

    /// Runs the next pending step only. Device-writing steps always need a click.
    func runNext() {
        if let next = steps.first(where: { $0.state != .done }) { runStep(next) }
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
