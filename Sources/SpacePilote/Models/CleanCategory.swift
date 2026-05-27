import Foundation

struct CleanItem: Codable {
    var path: String
    var sizeBytes: Int64
    var label: String?

    init(path: String, sizeBytes: Int64, label: String? = nil) {
        self.path = path
        self.sizeBytes = sizeBytes
        self.label = label
    }
}

struct CleanCategory: Codable {
    var id: String
    var name: String
    var safety: Safety
    var description: String
    var safetyReason: String
    var items: [CleanItem]
    var totalBytes: Int64
    var requiresExplicitConfirmation: Bool
    var scannerToken: String

    init(id: String, name: String, safety: Safety, description: String, safetyReason: String? = nil, items: [CleanItem], requiresExplicitConfirmation: Bool = false, scannerToken: String) {
        self.id = id
        self.name = name
        self.safety = safety
        self.description = description
        self.safetyReason = safetyReason ?? Self.defaultReason(for: safety)
        self.items = items
        self.totalBytes = items.reduce(0) { $0 + $1.sizeBytes }
        self.requiresExplicitConfirmation = requiresExplicitConfirmation
        self.scannerToken = scannerToken
    }

    private static func defaultReason(for safety: Safety) -> String {
        switch safety {
        case .safe: return "Cache regénéré automatiquement par l'application à l'usage."
        case .aggressive: return "Suppression nécessite un re-téléchargement ou ré-installation."
        }
    }

    /// Returns a copy with `items` filtered by the given index set.
    func filtered(by indices: Set<Int>) -> CleanCategory {
        let selected = indices.sorted().compactMap { idx -> CleanItem? in
            idx < items.count ? items[idx] : nil
        }
        return CleanCategory(
            id: id,
            name: name,
            safety: safety,
            description: description,
            safetyReason: safetyReason,
            items: selected,
            requiresExplicitConfirmation: requiresExplicitConfirmation,
            scannerToken: scannerToken
        )
    }
}
