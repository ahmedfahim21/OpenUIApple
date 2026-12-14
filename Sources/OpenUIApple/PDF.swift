import AppKit
import CoreText
import PDFKit
import SwiftUI
import OpenUILang

struct FormIssue: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// An editable PDFKit preview tied to the answer that created it.
///
/// Create a preview with ``AppleDocument/makeForm()`` when someone needs to
/// review a generated form before sharing it. The person edits fields in a
/// PDFView and confirms them once. The original window then refreshes its
/// summary from the committed values.
///
/// Keep the source document and the preview alive together. Use ``fieldCount``
/// to decide whether to show an Apply Changes button. See <doc:GettingStarted>
/// for the complete review and export sequence.
@MainActor
public final class AnswerForm {
    /// Display this document in a PDFView.
    ///
    /// Assign this object to the preview and retain the enclosing ``AnswerForm``. The form tracks exactly which PDF annotations correspond to fields in the live answer.
    ///
    /// ```swift
    /// let form = try document.makeForm()
    /// preview.document = form.pdf
    /// ```
    ///
    /// If you save a copy to disk, edits in another app stay in that copy. To commit the in-app preview, call ``apply()`` before discarding the form.
    public let pdf: PDFDocument
    /// Number of controls that can send changes back to the answer.
    ///
    /// Use the count to decide whether to offer Apply Changes. A form with a name, day selection and guest checkbox has three editable fields. Its summary and reset button add none.
    ///
    /// ```swift
    /// applyButton.isHidden = form.fieldCount == 0
    /// ```
    ///
    /// Several controls can share one binding. If two edits disagree, ``apply()`` rejects the changes together.
    public var fieldCount: Int { fields.count }
    private weak var owner: AppleDocument?
    private let revision: Int
    /// Each editable block with its widgets: one for most fields, one per option for a Radio.
    private let fields: [(Block, [PDFAnnotation])]

    fileprivate init(_ pdf: PDFDocument, owner: AppleDocument, fields: [(Block, [PDFAnnotation])]) {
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
        for (block, widgets) in fields {
            guard let widget = widgets.first else { continue }
            let value: PropValue
            if block.type == "Checkbox" || block.type == "Toggle" {
                value = .bool(widget.buttonWidgetState == .onState)
            } else if block.type == "Radio" {
                let chosen = widgets.first { $0.buttonWidgetState == .onState }?.buttonWidgetStateString
                value = .string(chosen ?? "")
            } else if block.type == "Stepper" || block.type == "Slider" {
                let text = widget.widgetStringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let text, let number = Double(text), number.isFinite else {
                    throw FormIssue("Enter a number for " + block.label)
                }
                value = .number(number)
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
            case "Slider", "Stepper":
                guard let number = value.number, let range = block.bounds, range.contains(number) else {
                    throw FormIssue("Enter " + block.label + " between " + block["min"].text + " and " + block["max"].text)
                }
                if block.type == "Stepper", let initial = block.value.number,
                   (number - initial).rounded() != number - initial {
                    throw FormIssue("Change " + block.label + " in steps of one")
                }
            case "TextArea":
                guard value.isString else { throw FormIssue("Expected text for " + block.label) }
            case "Input":
                guard value.isString else { throw FormIssue("Expected text for " + block.label) }
                if let error = validate(value, parseStructuredRules(block["rules"])) {
                    throw FormIssue(block.label + " — " + error)
                }
            case "Select", "Segmented", "Radio":
                guard value.isString, block.options.contains(value.text) else {
                    throw FormIssue("Choose an available option for " + block.label)
                }
            case "DatePicker":
                guard value.isString, CalendarDay.date(value.text) != nil else {
                    throw FormIssue("Enter " + block.label + " as YYYY-MM-DD")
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
    /// Steppers and sliders become numeric text fields. Checkboxes, inputs, selections and radio buttons become native form fields, and a Signature becomes a
    /// signature field, or the drawn signature when someone has signed. Charts print as vector graphics,
    /// tables as ruled rows, and Stamp and Watermark as marks on the page. Maps print as images after
    /// ``snapshotMaps()``, otherwise as coordinates. Buttons are omitted. PDF edits stay in that document.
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
    ///
    /// Use a form when a person needs to correct an answer in a PDFView. Keep the returned object until they apply or discard their edits. For a save-only workflow, use ``pdf()``.
    ///
    /// ```swift
    /// let form = try document.makeForm()
    /// preview.document = form.pdf
    /// applyButton.isHidden = form.fieldCount == 0
    /// ```
    ///
    /// If the original answer changes, create another preview before committing. See <doc:GettingStarted> for a complete review workflow.
    public func makeForm() throws -> AnswerForm {
        var fields: [(Block, [PDFAnnotation])] = []
        let data = NSMutableData()
        var page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let title = blocks.first { $0.type == "Heading" }?["text"].text ?? "Answer"
        let info = [kCGPDFContextTitle: title, kCGPDFContextCreator: "OpenUI Apple"] as CFDictionary
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &page, info) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let left: CGFloat = 48, width: CGFloat = 516
        let ink = NSColor(white: 0.1, alpha: 1), muted = NSColor(white: 0.42, alpha: 1)
        var headings: [(Int, CGFloat, String)] = []
        var widgets: [(Int, PDFAnnotation)] = []
        var index = 0
        var y: CGFloat = 742
        var headingCount = 0
        let watermark = blocks.last { $0.type == "Watermark" && !$0["text"].text.isEmpty }?["text"].text.uppercased()
        /// Opens a page and draws the watermark under everything else on it.
        func beginPage() {
            context.beginPDFPage(nil)
            guard let watermark else { return }
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            let mark = NSAttributedString(string: watermark, attributes: [
                .font: NSFont.systemFont(ofSize: 96), .foregroundColor: NSColor(white: 0, alpha: 0.06), .kern: 8
            ])
            let size = mark.size()
            context.saveGState()
            context.translateBy(x: page.midX, y: page.midY)
            context.rotate(by: .pi / 5)
            mark.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
            context.restoreGState()
            NSGraphicsContext.restoreGraphicsState()
        }
        beginPage()
        /// Starts a new page when fewer than `height` points remain. Returns whether it did.
        @discardableResult func reserve(_ height: CGFloat) -> Bool {
            guard y - height < 48 else { return false }
            context.endPDFPage()
            beginPage()
            index += 1
            y = 742
            return true
        }
        /// Draws AppKit content, such as a stamp, into the PDF page.
        func appKit(_ draw: () -> Void) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            draw()
            NSGraphicsContext.restoreGraphicsState()
        }
        func attributed(_ text: String, _ size: CGFloat, _ color: NSColor, mono: Bool = false) -> NSAttributedString {
            NSAttributedString(string: text, attributes: [
                .font: mono ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular) : NSFont.systemFont(ofSize: size),
                .foregroundColor: color
            ])
        }
        /// One line at a baseline, truncated to `room`, aligned to the left or right of its box.
        func line(_ text: String, x: CGFloat, baseline: CGFloat, room: CGFloat, size: CGFloat, color: NSColor, right: Bool = false, mono: Bool = false) {
            let full = CTLineCreateWithAttributedString(attributed(text, size, color, mono: mono))
            let ellipsis = CTLineCreateWithAttributedString(attributed("…", size, color))
            let fitted = CTLineCreateTruncatedLine(full, Double(room), .end, ellipsis) ?? full
            let drawn = CGFloat(CTLineGetTypographicBounds(fitted, nil, nil, nil))
            context.textPosition = CGPoint(x: right ? x + room - drawn : x, y: baseline)
            CTLineDraw(fitted, context)
        }
        func rule(_ at: CGFloat, gray: CGFloat = 0.86, thickness: CGFloat = 0.5) {
            context.setFillColor(NSColor(white: gray, alpha: 1).cgColor)
            context.fill(CGRect(x: left, y: at - thickness / 2, width: width, height: thickness))
        }
        /// Wrapped text across lines and pages.
        func write(_ text: String, size: CGFloat, color: NSColor = ink, inset: CGFloat = 0) {
            let string = attributed(text, size, color)
            let typesetter = CTTypesetterCreateWithAttributedString(string)
            var start = 0
            while start < string.length {
                let length = CTTypesetterSuggestLineBreak(typesetter, start, Double(width - inset))
                guard length > 0 else { break }
                reserve(size + 8)
                context.textPosition = CGPoint(x: left + inset, y: y - size)
                CTLineDraw(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: length)), context)
                y -= size + 6
                start += length
            }
        }
        /// A ruled table. Columns that hold only numbers or amounts are right aligned. The header repeats on each page.
        func table(_ header: [String], _ rows: [[String]]) {
            let columns = max(header.count, rows.map(\.count).max() ?? 0)
            guard columns > 0 else { return }
            let cell = { (row: [String], column: Int) in row.indices.contains(column) ? row[column] : "" }
            let amount = #/[-+]?[$€£¥₹]?\s?[-+]?[\d,]+(\.\d+)?\s?%?/#
            let numeric = (0..<columns).map { c in
                let values = rows.map { cell($0, c) }.filter { !$0.isEmpty }
                return !values.isEmpty && values.allSatisfy { $0.wholeMatch(of: amount) != nil }
            }
            var widths = (0..<columns).map { c in
                ([cell(header, c)] + rows.map { cell($0, c) }).map {
                    CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed($0, 10.5, ink)), nil, nil, nil))
                }.max()! + 18
            }
            let total = widths.reduce(0, +)
            if total > width { widths = widths.map { $0 * width / total } } else { widths[0] += width - total }
            func drawHeader() {
                var x = left
                for c in 0..<columns {
                    line(cell(header, c), x: x, baseline: y - 12, room: widths[c] - 12, size: 9.5, color: muted, right: numeric[c])
                    x += widths[c]
                }
                y -= 18
                rule(y, gray: 0.55)
            }
            reserve(46)
            drawHeader()
            for row in rows {
                if reserve(21) { drawHeader() }
                var x = left
                for c in 0..<columns {
                    line(cell(row, c), x: x, baseline: y - 14, room: widths[c] - 12, size: 10.5, color: ink, right: numeric[c], mono: numeric[c])
                    x += widths[c]
                }
                y -= 21
                rule(y)
            }
            y -= 6
        }
        /// A Swift Charts view drawn as vector graphics, in light appearance.
        func chart(_ data: ChartData) {
            let view = AnswerChart(data: data)
            let height = view.height
            reserve(height + 12)
            let renderer = ImageRenderer(content: view.frame(width: width, height: height).environment(\.colorScheme, .light))
            renderer.render { _, draw in
                context.saveGState()
                context.translateBy(x: left, y: y - height)
                draw(context)
                context.restoreGState()
            }
            y -= height + 12
        }
        for block in blocks {
            switch block.type {
            case "Button": continue
            case "Diagram":
                guard let drawing = Diagram(block), let light = NSAppearance(named: .aqua) else {
                    if streaming { continue }
                    throw FormIssue("Cannot print a diagram with invalid geometry.")
                }
                let height = width * 0.4
                reserve(height + 12)
                context.saveGState()
                context.translateBy(x: left, y: y)
                context.scaleBy(x: 1, y: -1)
                light.performAsCurrentDrawingAppearance {
                    drawing.draw(in: context, size: CGSize(width: width, height: height))
                }
                context.restoreGState()
                y -= height + 12
            case "Heading":
                let text = block["text"].text
                let size: CGFloat = headingCount == 0 ? 24 : 15
                if headingCount > 0 { y -= 8 }
                reserve(size + 16)
                headings.append((index, y, text))
                write(text, size: size)
                headingCount += 1
            case "Badge":
                write(block["text"].text.uppercased(), size: 9, color: muted)
            case "Text", "TextContent":
                write(block["text"].text, size: block["size"].text.hasPrefix("small") ? 10 : 11.5, color: NSColor(white: 0.22, alpha: 1))
            case "Divider":
                reserve(14)
                rule(y - 7, gray: 0.7)
                y -= 14
            case "Metric":
                reserve(26)
                line(block.label, x: left, baseline: y - 16, room: width * 0.6, size: 11, color: muted)
                line(block.value.text, x: left + width * 0.4, baseline: y - 16, room: width * 0.6, size: 14, color: ink, right: true, mono: true)
                y -= 24
                rule(y)
            case "Table":
                table(block["headers"].array.map(\.text), block["rows"].array.map { $0.array.map(\.text) })
            case _ where ChartData.types.contains(block.type):
                chart(ChartData(block))
            case "Map", "Route", "Area":
                if let image = mapImages[Self.mapKey(block)] {
                    reserve(272)
                    context.draw(image, in: CGRect(x: left, y: y - 260, width: width, height: 260))
                    y -= 268
                    for (i, pin) in block.pins.enumerated() { write("\(i + 1)   " + pin.name, size: 10.5, color: muted) }
                } else {
                    for text in block.lines { write(text, size: 11.5) }
                }
            case "PageBreak":
                if y < 742 { reserve(.infinity) }
                continue
            case "Watermark": continue
            case "Stamp":
                let text = block["text"].text
                guard !text.isEmpty else { continue }
                reserve(70)
                let box = CGRect(x: left + width - 200, y: y - 64, width: 200, height: 64)
                appKit { StampView.draw(text, color: StampView.color(block["tone"].text), in: box) }
                y -= 64
            case "Highlight":
                let top = y, firstPage = index
                write("“" + block["quote"].text + "”", size: 11, color: NSColor(white: 0.22, alpha: 1), inset: 12)
                if index == firstPage {
                    let bounds = CGRect(x: left + 8, y: y + 2, width: width - 8, height: top - y - 2)
                    let mark = PDFAnnotation(bounds: bounds, forType: .highlight, withProperties: nil)
                    mark.color = Highlight.color(block["tone"].text)
                    mark.contents = block["note"].text
                    mark.quadrilateralPoints = [
                        NSValue(point: CGPoint(x: 0, y: bounds.height)), NSValue(point: CGPoint(x: bounds.width, y: bounds.height)),
                        NSValue(point: .zero), NSValue(point: CGPoint(x: bounds.width, y: 0))
                    ]
                    widgets.append((index, mark))
                }
                if !block["note"].text.isEmpty { write(block["note"].text, size: 10.5, color: muted, inset: 12) }
            case "Signature":
                reserve(98)
                write(block.label, size: 10, color: muted)
                let box = CGRect(x: left, y: y - 64, width: 260, height: 60)
                rule(box.minY + 10, gray: 0.55)
                let strokes = Strokes.read(block.value)
                if strokes.isEmpty {
                    let field = PDFAnnotation(bounds: box, forType: .widget, withProperties: nil)
                    field.widgetFieldType = .signature
                    field.fieldName = "signature_\(widgets.count)"
                    field.contents = block.label
                    widgets.append((index, field))
                } else {
                    let ink = PDFAnnotation(bounds: box, forType: .ink, withProperties: nil)
                    ink.color = NSColor(calibratedRed: 0.08, green: 0.12, blue: 0.35, alpha: 1)
                    ink.border = PDFBorder()
                    ink.border?.lineWidth = 1.6
                    for path in Strokes.paths(strokes, in: CGRect(origin: .zero, size: box.size)) { ink.add(path) }
                    ink.contents = block.label + ", signed"
                    widgets.append((index, ink))
                }
                y -= 70
            case "Radio":
                reserve(22 + CGFloat(block.options.count) * 22)
                write(block.label, size: 10, color: muted)
                var group: [PDFAnnotation] = []
                let name = "radio_\(widgets.count)"
                for option in block.options {
                    reserve(22)
                    let widget = PDFAnnotation(bounds: CGRect(x: left, y: y - 16, width: 14, height: 14), forType: .widget, withProperties: nil)
                    widget.widgetFieldType = .button
                    widget.widgetControlType = .radioButtonControl
                    widget.fieldName = name
                    widget.buttonWidgetStateString = option
                    widget.buttonWidgetState = block.value.text == option ? .onState : .offState
                    widget.radiosInUnison = true
                    widget.backgroundColor = NSColor(white: 0.955, alpha: 1)
                    widget.contents = block.label + ": " + option
                    line(option, x: left + 24, baseline: y - 13, room: width - 24, size: 11.5, color: ink)
                    widgets.append((index, widget))
                    group.append(widget)
                    y -= 22
                }
                fields.append((block, group))
            case "Checkbox", "Toggle", "Input", "Select", "Segmented", "DatePicker", "TextArea", "Slider", "Stepper":
                let check = block.type == "Checkbox" || block.type == "Toggle"
                reserve(check ? 24 : 50)
                let top = y
                let firstPage = index
                write(block.label, size: check ? 11.5 : 10, color: check ? ink : muted, inset: check ? 24 : 0)
                let tall: CGFloat = block.type == "TextArea" ? 72 : 24
                if !check { reserve(tall + 4) }
                let bounds = check ? CGRect(x: left, y: top - 15, width: 14, height: 14)
                                   : CGRect(x: left, y: y - tall, width: width, height: tall)
                let field = PDFAnnotation(bounds: bounds, forType: .widget, withProperties: nil)
                field.fieldName = "field_\(widgets.count)"
                field.contents = block.label
                field.backgroundColor = NSColor(white: 0.955, alpha: 1)
                field.font = .systemFont(ofSize: 12)
                field.fontColor = .black
                if check {
                    field.widgetFieldType = .button
                    field.widgetControlType = .checkBoxControl
                    field.buttonWidgetStateString = "Yes"
                    field.buttonWidgetState = block.value == .bool(true) ? .onState : .offState
                    if y == top { y -= 20 }
                } else {
                    if block.type == "Select" || block.type == "Segmented" {
                        field.widgetFieldType = .choice
                        field.isListChoice = false
                        field.choices = block.options
                    } else {
                        field.widgetFieldType = .text
                        field.isMultiline = block.type == "TextArea"
                    }
                    field.widgetStringValue = block.value.text
                    y -= tall + 6
                }
                fields.append((block, [field]))
                widgets.append((check ? firstPage : index, field))
            default:
                for text in block.lines { write(text, size: 11.5) }
            }
            y -= 8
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
