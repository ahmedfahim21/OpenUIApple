import AppKit
import PDFKit
import Testing
@testable import OpenUIApple

@MainActor struct SurfaceTests {
    @Test func vectorMarksStayVectorAndRejectMalformedGeometry() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        doc.push(#"root = Diagram("Route", [["rect","teal",10,10,80,20],["circle","orange",90,30,8],["line","blue",30,30,90,90],["curve","ink",5,5,10,15,15,10,20,25],["text","ink",50,90,"Belvedere"]])"#)
        doc.finish()
        #expect(doc.errors.isEmpty)
        let view = AnswerView()
        view.display(doc)
        #expect(view.inspectableRows.first.flatMap { view.inspect($0.key) }?.nativeClass == "DiagramView")
        let pdf = try doc.pdf()
        #expect(pdf.string?.contains("Belvedere") == true)
        for bad in [#"["circle","blue",0,0,-5]"#, #"["rect","ink",2]"#, #"["line","ink",1,2,3,"bad"]"#,
                    #"["image","paper","https://example.com"]"#, #"["polygon","ink",1,2,3,4,5,6,7]"#] {
            doc.reset()
            doc.push("root = Diagram(\"Test\", [\(bad)])")
            doc.finish()
            #expect(!doc.errors.isEmpty)
            #expect(throws: (any Error).self) { try doc.pdf() }
        }
    }

    @Test func previewRetainsValidRowsUntilDrawingArrives() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        doc.push(#"root = Column([Heading("Draft"), plan])"# + "\n")
        doc.push(#"plan = Diagram("Room", [["rect","teal",10,"#)
        let preview = try doc.pdf()
        #expect(preview.string?.contains("Draft") == true)
        doc.push(#"10,80,20],["text","ink",20,50,"Studio"]])"#)
        doc.finish()
        let final = try doc.pdf()
        #expect(final.string?.contains("Studio") == true)
        #expect(doc.errors.isEmpty)
    }

    @Test func revealUpdatesOnlyTheBoundFaceAndPreservesAppearance() throws {
        _ = NSApplication.shared
        let doc = try AppleDocument()
        let view = AnswerView()
        view.componentAppearance = { id, _ in id == "question" ? NSAppearance(named: .darkAqua) : nil }
        doc.onChange = { [weak doc] in if let doc { view.display(doc) } }
        doc.push("""
        $shown = false
        $step = 1
        root = Column([status,question])
        status = Symbol("book","Vocabulary")
        question = Flashcard("Thank you","Merci","French",$shown)
        """)
        doc.finish()
        try #require(doc.errors.isEmpty)
        let panel = try #require(view.stack.arrangedSubviews.last as? AnswerPanelView)
        #expect(panel.appearance?.name == .darkAqua)
        #expect(view.stack.arrangedSubviews.first?.appearance == nil)
        let flip = try #require(panel.arrangedSubviews.last as? NSButton)
        flip.performClick(nil)
        #expect(doc.state == ["$shown":"true","$step":"1"])
        let labels = panel.arrangedSubviews.compactMap { ($0 as? NSTextField)?.stringValue }
        #expect(labels.contains("Merci"))
        view.componentAppearance = nil
        #expect(panel.appearance == nil)
        #expect(panel === view.stack.arrangedSubviews.last)
        for symbol in AnswerPanel.symbols.values {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil)
        }
        doc.reset()
        doc.push(#"root = Symbol("unknown","No icon")"#)
        doc.finish()
        #expect(doc.errors.count == 1)
    }
}
