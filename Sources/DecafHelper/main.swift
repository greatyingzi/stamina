import AppKit
import Foundation

final class LidHelperConnection: NSObject, DecafLidHelperProtocol {
    private let service: LidHelperService
    private let leaseID = UUID()

    init(service: LidHelperService) {
        self.service = service
    }

    func acquireLease(withReply reply: @escaping (Bool) -> Void) {
        service.addLease(leaseID, reply: reply)
    }

    func releaseLease(withReply reply: @escaping (Bool) -> Void) {
        service.removeLease(leaseID, reply: reply)
    }

    func ping(withReply reply: @escaping (Bool) -> Void) {
        reply(true)
    }

    func invalidated() {
        service.removeLease(leaseID, reply: nil)
    }
}

final class LidHelperService {
    private let policy = LidSleepPolicy()
    private var leases: Set<UUID> = []
    private let queue = DispatchQueue(label: "com.greatyingzi.decaf.helper.policy")

    init() {
        if policy.hasPendingRestore {
            queue.sync {
                let ok = policy.restorePendingIfNeeded()
                NSLog("DecafHelper: restored pending lid lease at startup: %@", ok ? "ok" : "failed")
            }
        }
    }

    func addLease(_ id: UUID, reply: @escaping (Bool) -> Void) {
        queue.async {
            let wasEmpty = self.leases.isEmpty
            self.leases.insert(id)
            let ok = wasEmpty ? self.policy.enable() : true
            if !ok {
                self.leases.remove(id)
            }
            NSLog("DecafHelper: acquire lease %@ -> %@ (leases=%d)", id.uuidString, ok ? "ok" : "failed", self.leases.count)
            reply(ok)
        }
    }

    func removeLease(_ id: UUID, reply: ((Bool) -> Void)? = nil) {
        queue.async {
            let removed = self.leases.remove(id) != nil
            var ok = true
            if removed && self.leases.isEmpty {
                ok = self.policy.disable()
                NSLog("DecafHelper: released last lease -> %@", ok ? "ok" : "failed")
            }
            reply?(ok)
        }
    }
}

final class LidHelperListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let service: LidHelperService

    init(service: LidHelperService) {
        self.service = service
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        let bundleID = NSRunningApplication(processIdentifier: newConnection.processIdentifier)?.bundleIdentifier ?? ""
        guard bundleID == DecafConstants.bundleIdentifier else {
            NSLog("DecafHelper: rejected connection from bundle %@", bundleID)
            return false
        }

        let connection = LidHelperConnection(service: service)
        newConnection.exportedInterface = NSXPCInterface(with: DecafLidHelperProtocol.self)
        newConnection.exportedObject = connection
        newConnection.invalidationHandler = { connection.invalidated() }
        newConnection.resume()
        return true
    }
}

let service = LidHelperService()
let listener = NSXPCListener(machServiceName: DecafHelperConstants.machService)
let delegate = LidHelperListenerDelegate(service: service)
listener.delegate = delegate
listener.resume()
RunLoop.main.run()
