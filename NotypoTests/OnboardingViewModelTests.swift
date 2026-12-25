import Testing
@testable import Notypo

@MainActor
struct OnboardingViewModelTests {

    @Test func continueInvalidatesPendingAdvance() throws {
        var pending: [OnboardingViewModel.Step] = [.accessibility, .appleIntelligence]
        let model = OnboardingViewModel { !pending.contains($0) }
        model.advance(from: .welcome)
        pending.removeFirst()
        let scheduled = try #require(model.autoAdvanceStep)

        model.advance(from: .accessibility)
        #expect(model.step == .appleIntelligence)
        #expect(model.autoAdvanceStep == nil)

        pending.removeAll()
        model.advance(from: scheduled)
        #expect(model.step == .appleIntelligence)
        #expect(model.autoAdvanceStep == .appleIntelligence)
    }

    @Test(arguments: [OnboardingViewModel.Step.accessibility, .appleIntelligence])
    func rechecksRequirementBeforeAdvancing(step: OnboardingViewModel.Step) throws {
        var ready = false
        let model = OnboardingViewModel { $0 != step || ready }
        model.advance(from: .welcome)
        #expect(model.step == step)
        #expect(!model.canAdvance)
        #expect(model.autoAdvanceStep == nil)

        ready = true
        #expect(model.canAdvance)
        let scheduled = try #require(model.autoAdvanceStep)
        ready = false
        model.advance(from: scheduled)
        #expect(model.step == step)
        #expect(!model.canAdvance)
        #expect(model.autoAdvanceStep == nil)

        ready = true
        model.advance(from: try #require(model.autoAdvanceStep))
        #expect(model.step == .shortcut)
        #expect(model.autoAdvanceStep == nil)
    }

    @Test func manualStepsNeverAdvanceAutomatically() {
        let model = OnboardingViewModel { _ in true }
        #expect(model.steps == [.welcome, .shortcut, .ready])
        for step in model.steps {
            #expect(model.step == step)
            #expect(model.autoAdvanceStep == nil)
            model.advance(from: step)
        }
        #expect(model.isLastStep)
    }
}
