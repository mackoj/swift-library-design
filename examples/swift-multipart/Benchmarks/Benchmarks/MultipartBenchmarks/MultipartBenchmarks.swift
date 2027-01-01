import Benchmark
import Multipart

// The budgets are in Thresholds/, one file for each benchmark.
let benchmarks: @Sendable () -> Void = {
  Benchmark.defaultConfiguration = .init(
    metrics: [.wallClock, .mallocCountTotal, .mallocBytesCount],
    warmupIterations: 5,
    maxDuration: .seconds(3),
    maxIterations: 1_000
  )

  Benchmark("Fields100") { _ in
    var form = MultipartForm()
    for _ in 0..<100 {
      form.append("Rex", named: "name")
    }
    blackHole(form.finish())
  }

  let file = [UInt8](repeating: 0x61, count: 1_000_000)
  Benchmark("File1MB") { _ in
    var form = MultipartForm()
    form.append(file, named: "photo", filename: "rex.png", contentType: .png)
    blackHole(form.finish())
  }
}
