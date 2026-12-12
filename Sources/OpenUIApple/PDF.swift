import AppKit
import CoreText
import PDFKit
import OpenUILang

struct FormIssue: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// An editable PDFKit preview tied to the answer that created it.
@MainActor
public final class AnswerForm {
    /// Display this document in a PDFView.
    public let pdf: PDFDocument
    /// Number of controls that can send changes back to the answer.
    public var fieldCount: Int { fields.count }
    private weak var owner: AppleDocument?
    private let revision: Int
    private let fields: [(Block, PDFAnnotation)]

    fileprivate init(_ pdf: PDFDocument, owner: AppleDocument, fields: [(Block, PDFAnnotation)]) {
        self.pdf = pdf
        self.owner = owner
        revision = owner.revision
        self.fields = fields
    }

    /// Validate edits and update all changed bindings together. End active PDF editing first.
    ///
    /// Throws if the answer has changed, a field is invalid or two edits conflict.
    /// A successful change refreshes dependent expressions and queries. Create a fresh
    /// preview for subsequent edits. Saved files are independent of the live answer.
    public func apply() throws {
        guard let owner else { throw FormIssue("The original answer has closed.") }
        var edits: [String: PropValue] = [:]
        for (block, widget) in fields {
            let value: PropValue
            if block.type == "Checkbox" || block.type == "Toggle" {
                value = .bool(widget.buttonWidgetState == .onState)
            } else {
                value = .string(widget.widgetStringValue ?? "")
            }
            guard value != block.value else { continue }
            if let prior = edits[block.field], prior != value {
                throw FormIssue("Conflicting edits for " + block.label)
            }
            edits[block.field] = value
        }
        for (block, _) in fields {
            guard let value = edits[block.field] else { continue }
            switch block.type {
            case "Input":
                guard value.isString else { throw FormIssue("Expected text for " + block.label) }
                if let error = validate(value, parseStructuredRules(block["rules"])) {
                    throw FormIssue(block.label + " — " + error)
                }
            case "Select", "Segmented":
                guard value.isString, block.options.contains(value.text) else {
                    throw FormIssue("Choose an available option for " + block.label)
                }
            default:
                guard value == .bool(true) || value == .bool(false) else {
                    throw FormIssue("Expected a checkbox for " + block.label)
                }
            }
        }
        try owner.commitForm(edits, revision: revision)
    }
}

extension AppleDocument {
    /// Creates a paginated, editable PDF snapshot of the current answer.
    ///
    /// Checkboxes, inputs and selections become native form fields. Tables, chart values and map coordinates print as text. Buttons are omitted. PDF edits stay in that document.
    ///
    /// ```swift
    /// let pdf = try document.pdf()
    /// guard let data = pdf.dataRepresentation() else {
    ///     throw CocoaError(.fileWriteUnknown)
    /// }
    /// try data.write(to: url, options: .atomic)
    /// ```
    ///
    /// - Throws: A Cocoa error if PDFKit cannot create the document or a page.
    public func pdf() throws -> PDFDocument { try makeForm().pdf }

    /// Creates a live preview. Call ``AnswerForm/apply()`` to commit PDF edits.
    public func makeForm() throws -> AnswerForm {
        var fields: [(Block, PDFAnnotation)] = []
        let data = NSMutableData()
        var page = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &page, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        var headings: [(Int, CGFloat, String)] = []
        var widgets: [(Int, PDFAnnotation)] = []
        var index = 0
        var y: CGFloat = 742
        context.beginPDFPage(nil)
        func reserve(_ height: CGFloat) {
            if y - height < 48 {
                context.endPDFPage()
                context.beginPDFPage(nil)
                index += 1
                y = 742
            }
        }
        func write(_ text: String, size: CGFloat, inset: CGFloat = 0) {
            let string = NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: size),
                .foregroundColor: NSColor.black
            ])
            let typesetter = CTTypesetterCreateWithAttributedString(string)
            var start = 0
            while start < string.length {
                let length = CTTypesetterSuggestLineBreak(typesetter, start, 516 - inset)
                guard length > 0 else { break }
                reserve(size + 8)
                context.textPosition = CGPoint(x: 48 + inset, y: y - size)
                CTLineDraw(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: length)), context)
                y -= size + 8
                start += length
            }
        }
        for block in blocks {
            switch block.type {
            case "Button": continue
            case "Heading":
                reserve(31)
                headings.append((index, y, block["text"].text))
                write(block["text"].text, size: 23)
            case "Checkbox", "Toggle", "Input", "Select", "Segmented":
                let check = block.type == "Checkbox" || block.type == "Toggle"
                reserve(check ? 22 : 54)
                let top = y
                let firstPage = index
                write(block.label, size: 13, inset: check ? 26 : 0)
                if !check { reserve(30) }
                let bounds = check ? CGRect(x: 48, y: top - 17, width: 16, height: 16)
                                   : CGRect(x: 48, y: y - 26, width: 516, height: 26)
                let field = PDFAnnotation(bounds: bounds, forType: .widget, withProperties: nil)
                field.fieldName = "field_\(widgets.count)"
                field.contents = block.label
                field.backgroundColor = NSColor(white: 0.95, alpha: 1)
                field.font = .systemFont(ofSize: 13)
                field.fontColor = .black
                if check {
                    field.widgetFieldType = .button
                    field.widgetControlType = .checkBoxControl
                    field.buttonWidgetStateString = "Yes"
                    field.buttonWidgetState = block.value == .bool(true) ? .onState : .offState
                    if y == top { y -= 22 }
                } else {
                    if block.type == "Select" || block.type == "Segmented" {
                        field.widgetFieldType = .choice
                        field.isListChoice = false
                        field.choices = block.options
                    } else { field.widgetFieldType = .text }
                    field.widgetStringValue = block.value.text
                    y -= 30
                }
                fields.append((block, field))
                widgets.append((check ? firstPage : index, field))
            default:
                for line in block.lines { write(line, size: 13) }
            }
            y -= 9
        }
        context.endPDFPage()
        // Embed destinations in the original page stream. A PDFKit save can
        // reuse unmodified page data and omit an outline added only in memory.
        if !headings.isEmpty {
            let entries: [[String: Any]] = headings.map { pageNumber, top, title in
                let rect = CGRect(x: 0, y: top - 31, width: page.width, height: 47)
                return [kCGPDFOutlineTitle as String: title,
                        kCGPDFOutlineDestination as String: pageNumber + 1,
                        kCGPDFOutlineDestinationRect as String: rect.dictionaryRepresentation]
            }
            CGPDFContextSetOutline(context, [kCGPDFOutlineChildren as String: entries] as CFDictionary)
        }
        context.closePDF()
        guard let pdf = PDFDocument(data: data as Data) else { throw CocoaError(.fileReadCorruptFile) }
        for (pageNumber, widget) in widgets {
            guard let target = pdf.page(at: pageNumber) else { throw CocoaError(.fileReadCorruptFile) }
            target.addAnnotation(widget)
        }
        return AnswerForm(pdf, owner: self, fields: fields)
    }
}
