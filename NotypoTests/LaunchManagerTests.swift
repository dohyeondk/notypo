import Foundation
import ServiceManagement
import Testing
@testable import Notypo

@MainActor
struct LaunchManagerTests {
    private final class StubLoginItem: LoginItem {
        var status: SMAppService.Status = .notRegistered
        var failure: Error?

        func register() throws {
            if let failure { throw failure }
            status = .enabled
        }

        func unregister() throws {
            if let failure { throw failure }
            status = .notRegistered
        }
    }

    @Test(arguments: [true, false])
    func failedChangeKeepsSystemSettingUntilRetry(enabled: Bool) {
        let service = StubLoginItem()
        service.status = enabled ? .enabled : .notRegistered
        let manager = LaunchManager(service: service)
        let error = CocoaError(.fileWriteNoPermission)
        service.failure = error

        manager.isEnabled = !enabled
        #expect(manager.isEnabled == enabled)
        #expect(manager.errorMessage == error.localizedDescription)

        service.failure = nil
        manager.isEnabled = !enabled
        #expect(manager.isEnabled == !enabled)
        #expect(manager.errorMessage == nil)
    }

    @Test func refreshReflectsApprovalInSystemSettings() {
        let service = StubLoginItem()
        service.status = .requiresApproval
        let manager = LaunchManager(service: service)
        manager.isEnabled = true
        #expect(manager.status == .requiresApproval)
        #expect(!manager.isEnabled)

        service.status = .enabled
        manager.refresh()
        #expect(manager.isEnabled)

        service.status = .notRegistered
        manager.refresh()
        #expect(!manager.isEnabled)
    }
}
