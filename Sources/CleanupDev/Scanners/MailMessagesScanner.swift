import Foundation

struct MailMessagesScanner: Scanner {
    let id = "mail-messages"
    let displayName = "Mail / Messages pièces jointes"

    func scan(config: AppConfig) -> CleanCategory? {
        var items: [CleanItem] = []

        let mailDownloads = DiskUtils.expandTilde("~/Library/Containers/com.apple.mail/Data/Library/Mail Downloads")
        let mailDownloadsSize = DiskUtils.folderSize(mailDownloads)
        if mailDownloadsSize > 0 {
            items.append(CleanItem(
                path: mailDownloads,
                sizeBytes: mailDownloadsSize,
                label: "Mail Downloads (pièces jointes ouvertes)"
            ))
        }

        let messagesAttachments = DiskUtils.expandTilde("~/Library/Messages/Attachments")
        let messagesSize = DiskUtils.folderSize(messagesAttachments)
        if messagesSize > 0 {
            items.append(CleanItem(
                path: messagesAttachments,
                sizeBytes: messagesSize,
                label: "Messages Attachments (iMessage)"
            ))
        }

        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Pièces jointes téléchargées par Mail.app et iMessage",
            safetyReason: "⚠ Pièces jointes potentiellement importantes (PDF reçus par mail, photos iMessage). Les emails et conversations restent intacts, mais les pièces jointes seront supprimées de Mac. iMessage peut re-télécharger depuis iCloud si Messages dans iCloud est actif.",
            items: items,
            requiresExplicitConfirmation: true,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
