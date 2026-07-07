import Foundation
import Observation
import ServiceManagement

@Observable
public final class LoginItemManager {
    public var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    public init() {}

    public func toggle() throws {
        if isEnabled {
            try SMAppService.mainApp.unregister()
        } else {
            try SMAppService.mainApp.register()
        }
    }
}
