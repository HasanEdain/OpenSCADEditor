import Foundation
import os

/// One Export Variants… batch: every file rendered through
/// `BatchExportJob`, a capped number at once, each file's state kept for
/// the sheet. A file that fails is reported while the rest render; Stop
/// ends the running renders and leaves the rest unwritten.
@Observable
final class BatchExportRun {

    /// What every file of a batch shares.
    struct Batch: Sendable {
        let text: String
        let document: URL?
        let setFile: ParameterSetFile
        let folder: URL
        let executable: URL
        let searchPath: LibrarySearchPath?
        let features: [String]
    }

    /// OpenSCAD's renderer is multithreaded itself, so one render per two
    /// processors, as `Tools/scad-batch` runs them.
    static let processorsPerJob = 2
    static var defaultJobs: Int { max(1, ProcessInfo.processInfo.activeProcessorCount / processorsPerJob) }
    /// The name the set file's copy takes in the batch's scratch folder.
    static let setFileName = "sets.json"

    private(set) var files: [BatchFile] = []
    private(set) var states: [BatchFileState] = []
    private(set) var isRunning = false
    private var task: Task<Void, Never>?

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "batch")

    /// Whether a batch has been started here: its files are shown.
    var hasStarted: Bool { !files.isEmpty }

    /// How many files ended as `outcome`.
    func count(_ outcome: BatchFileOutcome) -> Int {
        states.filter { $0 == .finished(outcome) }.count
    }

    /// How many files failed, whatever their reason.
    var failedCount: Int {
        states.filter { if case .finished(.failed) = $0 { true } else { false } }.count
    }

    /// Renders `files` of `batch`, at most `jobs` at once, unless a batch is running. OpenSCAD reads a
    /// copy of the set file's bytes, the ones its sets were listed from.
    func start(_ files: [BatchFile], of batch: Batch, jobs: Int = defaultJobs,
               run: @escaping RenderJob.Runner = RenderJob.processRunner) {
        guard !isRunning else {
            Self.logger.error("a batch was started while one runs")
            return
        }
        self.files = files
        states = Array(repeating: .waiting, count: files.count)
        isRunning = true
        let scratch = FileManager.default.temporaryDirectory.appending(path: "Export-\(UUID().uuidString)", directoryHint: .isDirectory)
        let setFile = scratch.appending(path: Self.setFileName)
        do {
            try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
            try batch.setFile.data.write(to: setFile)
        } catch {
            Self.logger.error("a batch's set file couldn't be copied: \(error.localizedDescription, privacy: .public)")
            RenderJob.discard(scratch)
            states = Array(repeating: .finished(.failed(reason: "the set file couldn't be copied")), count: files.count)
            isRunning = false
            return
        }
        task = Task {
            await render(batch, setFile: setFile, scratch: scratch, jobs: max(1, jobs), run: run)
            RenderJob.discard(scratch)
            states = states.map { $0 == .waiting ? .finished(.stopped) : $0 }
            isRunning = false
            task = nil
            log()
        }
    }

    /// Stops the renders running, and leaves the files waiting unwritten.
    func stop() {
        task?.cancel()
    }

    /// Returns once the running batch, if any, has finished.
    func finished() async {
        await task?.value
    }

    /// Renders each file in turn, `jobs` at a time, a new one starting as
    /// one finishes, none once stopped.
    private func render(_ batch: Batch, setFile: URL, scratch: URL, jobs: Int, run: @escaping RenderJob.Runner) async {
        let requests = files.map { file in
            BatchExportJob.Request(file: file, text: batch.text, document: batch.document, setFile: setFile,
                                   folder: batch.folder, executable: batch.executable, searchPath: batch.searchPath,
                                   features: batch.features)
        }
        await withTaskGroup(of: (Int, BatchFileOutcome).self) { group in
            var next = 0
            while next < requests.count, next < jobs {
                start(next, of: requests, in: &group, scratch: scratch, run: run)
                next += 1
            }
            while let (index, outcome) = await group.next() {
                states[index] = .finished(outcome)
                guard next < requests.count, !Task.isCancelled else { continue }
                start(next, of: requests, in: &group, scratch: scratch, run: run)
                next += 1
            }
        }
    }

    private func start(_ index: Int, of requests: [BatchExportJob.Request], in group: inout TaskGroup<(Int, BatchFileOutcome)>,
                       scratch: URL, run: @escaping RenderJob.Runner) {
        states[index] = .rendering
        let request = requests[index]
        group.addTask { (index, await BatchExportJob.run(request, scratch: scratch, run: run)) }
    }

    private func log() {
        let json = #"{"event": "batch.finished", "v": 1, "files": \#(files.count), "written": \#(count(.written)), "failed": \#(failedCount), "stopped": \#(count(.stopped))}"#
        Self.logger.notice("\(json, privacy: .public)")
    }
}
