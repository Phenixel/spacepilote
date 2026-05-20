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
    var items: [CleanItem]
    var totalBytes: Int64
    var requiresExplicitConfirmation: Bool
    var scannerToken: String

    init(id: String, name: String, safety: Safety, description: String, items: [CleanItem], requiresExplicitConfirmation: Bool = false, scannerToken: String) {
        self.id = id
        self.name = name
        self.safety = safety
        self.description = description
        self.items = items
        self.totalBytes = items.reduce(0) { $0 + $1.sizeBytes }
        self.requiresExplicitConfirmation = requiresExplicitConfirmation
        self.scannerToken = scannerToken
    }
}
