import Foundation
import MinecraftBedrockLauncherCore

@MainActor
final class ModsViewModel: ObservableObject {
    @Published var installed: [InstalledMod] = []
    @Published var catalog: [ModCatalogItem] = []
    @Published var isLoadingCatalog = false
    @Published var didFailLoadingCatalog = false
    @Published var busyCatalogNames: Set<String> = []
    @Published var isImporting = false
    @Published var errorMessage: String?

    let modsFolderURL: URL
    private let manager: ModManager
    private static var sessionCatalog: (versionName: String?, items: [ModCatalogItem])?

    init(paths: AppPaths) {
        modsFolderURL = paths.modsURL
        manager = ModManager(paths: paths)
        installed = manager.installedMods()
        catalog = Self.sessionCatalog?.items ?? []
    }

    func reload() {
        installed = manager.installedMods()
    }

    func loadCatalog(minecraftVersionName: String?) async {
        guard !isLoadingCatalog,
              catalog.isEmpty || Self.sessionCatalog?.versionName != minecraftVersionName else {
            return
        }
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        do {
            catalog = try await ModCatalog().fetch(minecraftVersionName: minecraftVersionName)
            Self.sessionCatalog = (minecraftVersionName, catalog)
            didFailLoadingCatalog = false
        } catch {
            didFailLoadingCatalog = catalog.isEmpty
        }
    }

    func installedMod(for item: ModCatalogItem) -> InstalledMod? {
        installed.first { $0.catalogName == item.name }
    }

    func setEnabled(_ isEnabled: Bool, for mod: InstalledMod) {
        perform {
            try manager.setEnabled(isEnabled, for: mod)
        }
    }

    func remove(_ mod: InstalledMod) {
        perform {
            try FileManager.default.trashItem(at: mod.directoryURL, resultingItemURL: nil)
        }
    }

    func install(_ item: ModCatalogItem) async {
        guard !busyCatalogNames.contains(item.name) else {
            return
        }
        busyCatalogNames.insert(item.name)
        defer { busyCatalogNames.remove(item.name) }
        do {
            try await manager.install(item)
        } catch {
            errorMessage = error.localizedDescription
        }
        reload()
    }

    func importFiles(_ urls: [URL]) async {
        isImporting = true
        defer { isImporting = false }
        let manager = manager
        var failures: [String] = []
        for url in urls {
            let isScoped = url.startAccessingSecurityScopedResource()
            defer {
                if isScoped {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            do {
                _ = try await runOffMain { try manager.install(from: url) }
            } catch {
                failures.append(error.localizedDescription)
            }
        }
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
        reload()
    }

    private func perform(_ operation: () throws -> Void) {
        do {
            try operation()
        } catch {
            errorMessage = error.localizedDescription
        }
        reload()
    }
}
