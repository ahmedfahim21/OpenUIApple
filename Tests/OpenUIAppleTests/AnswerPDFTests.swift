import AppKit
import CoreSpotlight
import OpenUIApple
import PDFKit
import Testing

@MainActor
struct AnswerPDFTests {
    @Test func destinationsUseTheReviewedBytes() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        doc.push(#"root = Text("Private note")"#)
        doc.finish()
        let pdf = try doc.pdf()
        let page = try #require(pdf.page(at: 0))
        let mark = PDFAnnotation(bounds: CGRect(x: 40, y: 80, width: 30, height: 20), forType: .text, withProperties: nil)
        mark.contents = "Reviewed"
        page.addAnnotation(mark)
        let file = try AnswerPDF(pdf, filename: "Review.pdf")
        page.removeAnnotation(mark)
        let intent = file.intentFile
        #expect(intent.filename == file.filename)
        #expect(intent.data == file.data)
        #expect(intent.type == .pdf)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
        let saved = try file.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(saved.url == url)
        #expect(saved.previewItemURL == url)
        #expect(saved.previewItemTitle == url.lastPathComponent)
        #expect(try Data(contentsOf: url) == file.data)
        let copy = try #require(PDFDocument(url: url)?.page(at: 0))
        #expect(copy.annotations.contains { $0.contents == "Reviewed" })
        let item = saved.searchableItem(id: "doc-42", domain: "reports", title: "Review")
        #expect(item.uniqueIdentifier == "doc-42")
        #expect(item.domainIdentifier == "reports")
        #expect(item.attributeSet.title == "Review")
        #expect(item.attributeSet.textContent == nil)
        #expect(item.attributeSet.contentURL == nil)
        #expect(throws: CocoaError.self) { try AnswerPDF(pdf, filename: "../Review.pdf") }
        #expect(throws: CocoaError.self) { try file.write(to: url.deletingPathExtension()) }
    }
}
