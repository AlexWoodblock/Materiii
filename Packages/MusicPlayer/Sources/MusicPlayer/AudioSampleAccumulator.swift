import Atomics
import Foundation

final class AudioSampleAccumulator: @unchecked Sendable {
    private let buffer: UnsafeMutablePointer<Float>
    private let capacity: Int
    private let writeCount = ManagedAtomic<Int>(0)
    private let readCount = ManagedAtomic<Int>(0)

    init(capacity: Int) {
        self.capacity = capacity
        buffer = UnsafeMutablePointer<Float>.allocate(capacity: capacity)
        buffer.initialize(repeating: 0, count: capacity)
    }

    func write(samples: UnsafePointer<Float>, count: Int) {
        var wc = writeCount.load(ordering: .relaxed)
        for i in 0 ..< count {
            buffer[wc % capacity] = samples[i]
            wc &+= 1
        }
        writeCount.store(wc, ordering: .releasing)
    }

    func read(into destination: UnsafeMutablePointer<Float>, maxCount: Int) -> Int {
        let wc = writeCount.load(ordering: .acquiring)
        let rc = readCount.load(ordering: .relaxed)
        let available = wc &- rc
        let count = min(maxCount, available)
        var rci = rc
        for i in 0 ..< count {
            destination[i] = buffer[rci % capacity]
            rci &+= 1
        }
        readCount.store(rci, ordering: .releasing)
        return count
    }

    func readLatest(into destination: UnsafeMutablePointer<Float>, maxCount: Int) -> Int {
        let wc = writeCount.load(ordering: .acquiring)
        let available = min(maxCount, capacity, wc)
        guard available > 0 else { return 0 }

        let start = wc &- available
        for i in 0 ..< available {
            destination[i] = buffer[(start + i) % capacity]
        }
        readCount.store(wc, ordering: .releasing)
        return available
    }

    var availableSamples: Int {
        writeCount.load(ordering: .acquiring) &- readCount.load(ordering: .relaxed)
    }

    func reset() {
        writeCount.store(0, ordering: .relaxed)
        readCount.store(0, ordering: .relaxed)
    }

    deinit {
        buffer.deallocate()
    }
}
