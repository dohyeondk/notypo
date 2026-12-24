import AppKit
import Foundation
import FoundationModels
import Observation

@MainActor
@Observable
final class ProofreadService {

    static let shared = ProofreadService()

    private let model = SystemLanguageModel.default
    var availability: SystemLanguageModel.Availability { model.availability }

    private static let toneGuideKey = "toneGuide"

    var toneGuide: String = UserDefaults.standard.string(forKey: toneGuideKey) ?? "" {
        didSet { UserDefaults.standard.set(toneGuide, forKey: Self.toneGuideKey) }
    }

    func openAppleIntelligenceSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
