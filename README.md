# OpenUI Apple

Render streamed OpenUI Lang in a macOS app. The package uses the official OpenUILang 1.3.0 parser and evaluator. AppKit draws the controls, MapKit displays pins and PDFKit creates editable documents.

[Developer guide](https://ahmedfahim21.github.io/OpenUIApple/) · [Examples](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/) · [Sample PDF](docs/registration.pdf)

![OpenUI Apple playground](Sources/OpenUIApple/OpenUIApple.docc/Resources/Studio.png)

## Run the playground

Use macOS 14 or later and Xcode 27 with Swift 6.4. The first build downloads Swift packages. No model or key is required.

```sh
git clone https://github.com/ahmedfahim21/OpenUIApple.git
cd OpenUIApple
swift run Playground
```

Choose Trip checklist and press Replay. Toggle a checkbox as the remaining components arrive. Try the Registration form in PDFKit or Walking tour in MapKit. Map tiles need internet access.

## Add to an app

Add this package URL to Xcode at version 0.2.0 and link OpenUIApple. Keep the document alive for the lifetime of the view.

```swift
import OpenUIApple

@MainActor
func example() throws -> (AppleDocument, AnswerView) {
    let model = try AppleDocument()
    let view = AnswerView()
    model.onChange = { [weak model, weak view] in
        if let model { view?.display(model) }
    }
    model.push("root = Card([title, task])\n")
    model.push("title = Heading(\"Packing\")\n")
    model.push("task = Checkbox(\"Charger\", false)")
    model.finish()
    return (model, view)
}
```

Call `push` with incremental text and inspect `errors` after `finish`. The package supports the 25 components in the [reference](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/components/) plus typed native extensions, validated fields and opt-in host events. It does not run remote tools. PDF export preserves form fields and prints data from maps, tables and charts as text.

## Verify

Run `swift test` for parser, control and PDF checks. Run `swift run Playground --examples` on a Mac with a graphical session to replay every sample and regenerate the gallery in `.build/gallery`. Run `bash scripts/docs.sh` with Xcode 27 and Node 22.15+ to build the DocC site and assistant indexes.
