import AppKit
import CoreText
import PDFKit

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
    public func pdf() throws -> PDFDocument {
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
                widgets.append((check ? firstPage : index, field))
            default:
                for line in block.lines { write(line, size: 13) }
            }
            y -= 9
        }
        context.endPDFPage()
        context.closePDF()
        guard let pdf = PDFDocument(data: data as Data) else { throw CocoaError(.fileReadCorruptFile) }
        for (pageNumber, widget) in widgets {
            guard let target = pdf.page(at: pageNumber) else { throw CocoaError(.fileReadCorruptFile) }
            target.addAnnotation(widget)
        }
        if !headings.isEmpty {
            let outline = PDFOutline()
            for (pageNumber, top, title) in headings {
                guard let page = pdf.page(at: pageNumber) else { throw CocoaError(.fileReadCorruptFile) }
                let entry = PDFOutline()
                entry.label = title
                entry.destination = PDFDestination(page: page, at: CGPoint(x: 0, y: top + 16))
                outline.insertChild(entry, at: outline.numberOfChildren)
            }
            pdf.outlineRoot = outline
        }
        return pdf
    }
}
