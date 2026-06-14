import Foundation

// TODOWDB: after writing, make an atomic copy to avoid read and write lock contention
final class AudioSampleAccumulator: @unchecked Sendable {
    private let buffer: UnsafeMutablePointer<Float>
    private let capacity: Int
    private var writeIndex: Int = 0
    private var sampleCount: Int = 0
    private let lock = NSLock()

    init(capacity: Int) {
        self.capacity = capacity
        self.buffer = UnsafeMutablePointer<Float>.allocate(capacity: capacity)
        buffer.initialize(repeating: 0, count: capacity)
    }

    func write(samples: UnsafePointer<Float>, count: Int) {
        lock.lock()
        for i in 0..<count {
            buffer[writeIndex] = samples[i]
            writeIndex = (writeIndex + 1) % capacity
            if sampleCount < capacity {
                sampleCount += 1
            }
        }
        lock.unlock()
    }

    func read(into destination: UnsafeMutablePointer<Float>, maxCount: Int) -> Int {
        lock.lock()
        let count = min(maxCount, sampleCount)
        let startIndex = (writeIndex - sampleCount + capacity) % capacity
        for i in 0..<count {
            destination[i] = buffer[(startIndex + i) % capacity]
        }
        sampleCount -= count
        lock.unlock()
        return count
    }

    var availableSamples: Int {
        lock.lock()
        let count = sampleCount
        lock.unlock()
        return count
    }

    deinit {
        buffer.deallocate()
    }
}
