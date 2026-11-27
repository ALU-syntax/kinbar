import Darwin
import Foundation

/// Process queries used when merging sessions; abstracted so tests can fake them.
public protocol ProcessInspecting {
    func isAlive(_ pid: Int32) -> Bool
    func tty(of pid: Int32) -> String?
}

/// Real implementation backed by `kill(2)` and `sysctl(3)`.
public struct SystemProcessInspector: ProcessInspecting {
    public init() {}

    public func isAlive(_ pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        return kill(pid, 0) == 0 || errno == EPERM
    }

    public func tty(of pid: Int32) -> String? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let dev = info.kp_eproc.e_tdev
        guard dev != -1, let name = devname(dev, S_IFCHR) else { return nil }
        return "/dev/" + String(cString: name)
    }
}
