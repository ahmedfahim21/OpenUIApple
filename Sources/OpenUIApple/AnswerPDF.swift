import AppIntents
import CoreSpotlight
import CoreTransferable
import PDFKit
import QuickLookUI
import UniformTypeIdentifiers

/// An immutable PDF export for ShareLink, drag and drop, and Shortcuts.
/// Construct it from the reviewed PDFKit document to preserve its annotations and form edits.
public struct AnswerPDF: Transferable, Sendable {
    /// The exact bytes shared by every destination.
    public let data: Data
    /// A display name supplied by the host, never a path.
    public let filename: String

    /// Freeze the current PDF, including edits made after generating the answer.
    @MainActor
    public init(_ document: PDFDocument, filename: String) throws {
        guard !filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              filename.rangeOfCharacter(from: CharacterSet(charactersIn: "/:").union(.controlCharacters)) == nil,
              filename.lowercased().hasSuffix(".pdf"), filename.count > 4 else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        guard let data = document.dataRepresentation() else { throw CocoaError(.fileWriteUnknown) }
        self.filename = filename
        self.data = data
    }

    /// Offer a PDF representation with its original filename to sharing destinations.
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { $0.data }
            .suggestedFileName { $0.filename }
    }

    /// Return this file from a host-owned App Intent.
    public var intentFile: IntentFile { IntentFile(data: data, filename: filename, type: .pdf) }

    /// Write to a host-selected URL. Keep the file available for the lifetime of the preview.
    @discardableResult
    public func write(to url: URL) throws -> SavedAnswer {
        guard url.isFileURL, url.pathExtension.lowercased() == "pdf" else {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        try data.write(to: url, options: .atomic)
        return SavedAnswer(url)
    }
}

/// A saved file for Quick Look and optional indexing. Saving never updates Spotlight automatically.
public final class SavedAnswer: NSObject, QLPreviewItem {
    /// The saved PDF location.
    public let url: URL
    fileprivate init(_ url: URL) { self.url = url }

    /// Location requested by a Quick Look panel.
    public var previewItemURL: URL? { url }
    /// Display name from the final save destination.
    public var previewItemTitle: String? { url.lastPathComponent }

    /// Describe an item without copying the answer text or its form values into the index.
    /// Supply stable host identifiers so the same item can be updated and removed.
    public func searchableItem(id: String, domain: String, title: String) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .pdf)
        attributes.title = title
        return CSSearchableItem(uniqueIdentifier: id, domainIdentifier: domain, attributeSet: attributes)
    }
}
