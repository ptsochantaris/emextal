import Foundation
import MLX

@Observable
final class MemoryStats {
    var active = ""
    var activePeak = ""

    var cache = ""
    var cacheLimit = ""

    var total = ""
    var totalLimit = ""

    var activePercent: CGFloat = 0
    var cachePercent: CGFloat = 0

    /// Size of the loaded model's lookup tables that stay on disk. MLX counts them as active memory, but
    /// only the few rows in use are ever read in.
    static var bytesOnDisk = 0

    private func update() {
        let activeBytes = max(0, Memory.activeMemory - Self.bytesOnDisk)
        active = memoryFormatter.format(Int64(activeBytes))
        activePeak = memoryFormatter.format(Int64(max(activeBytes, Memory.peakMemory - Self.bytesOnDisk)))

        let limit64 = Int64(Memory.memoryLimit)

        cache = memoryFormatter.format(Int64(Memory.cacheMemory))
        cacheLimit = memoryFormatter.format(limit64)

        let sum = activeBytes + Memory.cacheMemory
        total = memoryFormatter.format(Int64(sum))
        totalLimit = memoryFormatter.format(limit64)

        let limit = CGFloat(limit64)
        activePercent = CGFloat(activeBytes) / limit
        cachePercent = CGFloat(Memory.cacheMemory) / limit
    }

    init() {
        Task { [weak self] in
            while !Task.isCancelled {
                self?.update()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    deinit {
        log("\(Self.self) deinit")
    }
}
