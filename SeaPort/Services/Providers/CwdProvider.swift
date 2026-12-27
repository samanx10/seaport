import Foundation

/// Adds the owning process's working directory, executable, open file
/// count, project name and framework.
public struct CwdProvider: EnrichmentProvider {
    private let processController: ProcessController
    private let resolver = ProjectResolver(fileSystem: RealFileSystem())

    public init(processController: ProcessController) {
        self.processController = processController
    }

    public func enrich(_ port: PortInfo) async -> Enrichment {
        let details = try? await processController.inspect(pid: port.pid)
        guard !Task.isCancelled else { return Enrichment() }
        let launch = ProcessArgsService.read(pid: port.pid)
        let commandPath = details?.commandPath ?? launch?.executablePath
        let project = resolver.resolve(
            workingDirectory: details?.workingDirectory,
            executablePath: commandPath,
            arguments: launch?.arguments ?? []
        )
        return Enrichment(
            framework: project.framework,
            projectName: project.name,
            workingDirectory: details?.workingDirectory,
            commandPath: commandPath,
            openFileCount: details?.openFileCount
        )
    }
}
