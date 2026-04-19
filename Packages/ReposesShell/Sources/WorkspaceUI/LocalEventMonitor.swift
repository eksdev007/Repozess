import AppKit

final class LocalEventMonitor {
    private var token: Any?

    init(matching mask: NSEvent.EventTypeMask, handler: @escaping (NSEvent) -> NSEvent?) {
        token = NSEvent.addLocalMonitorForEvents(matching: mask, handler: handler)
    }

    deinit {
        remove()
    }

    func remove() {
        guard let token else {
            return
        }

        NSEvent.removeMonitor(token)
        self.token = nil
    }
}
