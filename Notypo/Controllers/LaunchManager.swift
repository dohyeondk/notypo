import Observation
import ServiceManagement

protocol LoginItem {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItem {}

@MainActor
@Observable
final class LaunchManager {

    static let shared = LaunchManager(service: SMAppService.mainApp)

    private let service: any LoginItem
    private(set) var status: SMAppService.Status
    private(set) var errorMessage: String?

    init(service: any LoginItem) {
        self.service = service
        status = service.status
    }

    var isEnabled: Bool {
        get { status == .enabled }
        set {
            refresh()
            guard newValue != isEnabled, status != .requiresApproval else { return }
            do {
                if newValue {
                    try service.register()
                } else {
                    try service.unregister()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            status = service.status
        }
    }

    func refresh() {
        status = service.status
        errorMessage = nil
    }
}
