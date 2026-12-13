import Dependencies
import Foundation
import UIKit.UIDevice

extension DependencyValues {
    public var syncDevice: SynchronizedDevice {
        get { self[SynchronizedDeviceKey.self] }
        set { self[SynchronizedDeviceKey.self] = newValue }
    }
}

enum SynchronizedDeviceKey: DependencyKey {
    static var liveValue: SynchronizedDevice { SynchronizedDevice() }
}

/// Reads `UIDevice` on the main thread, so it can be read from any thread.
public struct SynchronizedDevice: Sendable {
    public var name: String { Self.runOnMain { UIDevice.current.name } }
    public var modelName: String { Self.runOnMain { Self.deviceModelName() } }
    public var systemName: String { Self.runOnMain { UIDevice.current.systemName } }
    public var systemVersion: String { Self.runOnMain { UIDevice.current.systemVersion } }
    public var identifierForVendor: String? { Self.runOnMain { UIDevice.current.identifierForVendor?.uuidString } }
}

extension SynchronizedDevice {
    private static func deviceModelName() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)

        let data = Data(bytes: &systemInfo.machine, count: MemoryLayout.size(ofValue: systemInfo.machine))
        guard let identifier = String(bytes: data, encoding: .ascii) else {
            return "Unknown"
        }
        return identifier.trimmingCharacters(in: .controlCharacters)
    }

    private static func runOnMain<T>(_ block: @escaping @MainActor () -> T) -> T where T: Sendable {
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                block()
            }
        } else {
            DispatchQueue.main.sync {
                block()
            }
        }
    }
}
