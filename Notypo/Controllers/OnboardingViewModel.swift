import Observation

@MainActor
@Observable
final class OnboardingViewModel {

    enum Step: Equatable {
        case welcome
        case accessibility
        case appleIntelligence
        case shortcut
        case ready

        @MainActor
        var isReady: Bool {
            switch self {
            case .accessibility:
                AccessibilityManager.shared.isGranted
            case .appleIntelligence:
                ProofreadService.shared.availability == .available
            case .welcome, .shortcut, .ready:
                true
            }
        }
    }

    private static let requirements: [Step] = [.accessibility, .appleIntelligence]
    private let isReady: (Step) -> Bool

    let steps: [Step]
    private(set) var currentStep = 0

    var step: Step { steps[currentStep] }
    var isLastStep: Bool { step == .ready }
    var canAdvance: Bool { isReady(step) }
    var autoAdvanceStep: Step? {
        Self.requirements.contains(step) && canAdvance ? step : nil
    }

    init(isReady: @escaping (Step) -> Bool = { $0.isReady }) {
        self.isReady = isReady
        let pending = Self.requirements.filter { !isReady($0) }
        steps = [.welcome] + pending + [.shortcut, .ready]
    }

    func advance(from expectedStep: Step) {
        guard step == expectedStep, canAdvance, !isLastStep else { return }
        currentStep += 1
    }
}
