# ``OpenUIApple``

A Swift package for rendering streamed OpenUI Lang in macOS apps with AppKit, MapKit and PDFKit.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

“What would an extra night in Kyoto cost?” A travel app could answer with a number. Give the traveler a stepper for nights and a switch for the rail pass, and they can try several plans while the original question is still fresh.

@Image(source: "Travel.png", alt: "A $565 Kyoto estimate in the optional playground. The inspector shows the request, the program and the values behind the controls.")

Four nights at $120 plus an $85 pass cost $565. Increase the stay to five nights and the total becomes $685. Turn off the pass and it falls to $600. Each edit updates the bars and the total on the Mac, without another model request.

## How an answer becomes an interface

Your app tells the model which components it can use. The model returns a short text program in OpenUI Lang. The program describes the controls, their values and the relationships between them. In the travel example, the total depends on three values the traveler can change.

@Image(source: "AnswerFlow.svg", alt: "AppleDocument receives OpenUI Lang and combines it with local edits for AppKit controls, MapKit locations and PDFKit forms.")

Keep one ``AppleDocument`` for each answer. As text arrives, it resolves the parts it understands and tells the view what changed. A traveler can adjust the number of nights before the cost chart arrives. The chart reads the updated value when it appears.

The document belongs to your app. You decide where to display it, which data to provide and whether a button can request an external action. A sign-up sheet can become a PDF with a signature field. A lease can come back with its risky clauses highlighted. A list of museum stops can become a walking route from Apple Maps.

## Choose a starting point

- Explore an answer. Open <doc:Examples> to try 16 everyday requests, such as an invoice with a PAID stamp, a lease review or a delivery run with drive times, with the programs and native controls they produce. The sample Mac app replays saved responses without credentials.
- Build a view. Follow <doc:GettingStarted> to install the package and show an interactive checklist in AppKit or SwiftUI.
- Connect a model. Use <doc:Components> to choose the right signatures, then follow <doc:Streaming> to deliver text and preserve edits.

## Conformance

The package runs the OpenUI Lang 1.0 conformance fixtures in its test suite. Programs stream through ``AppleDocument`` and interaction cases click and type into real AppKit controls. It passes 58 of 59 program cases and all 12 interaction cases. The remaining case, a plain list of actions used as data, fails in the reference parser the package depends on and is tracked as a known issue.

## Where the answer can go

The library runs on macOS 14 and later. A file, a shared window and a companion app each let someone use an answer in a different way.

### Sign up on iPad

Send the [sample sign-up](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf) to a volunteer. They can use [Preview on iPad](https://support.apple.com/guide/ipad/ipadee2d1363/ipados) to complete the fields and add a signature with Apple Pencil. The result is a separate file. Only edits made in your live ``AnswerForm`` can flow back through ``AnswerForm/apply()``.

### Compare a budget on Apple TV

In Travel budget, close the inspector and [share the Mac window over AirPlay](https://support.apple.com/guide/mac-help/mchld7e543a0/mac). One person changes the number of nights on the Mac while everyone sees the updated total on the TV. The controls run on the Mac.

### Review a dashboard on Apple Vision Pro

Use [Mac Virtual Display](https://support.apple.com/118521) to keep Studio metrics visible beside a planning document. The Mac continues rendering the answer. A native spatial interface would require a visionOS target.

### Take one task to Apple Watch

A companion app could show the next stop from Delivery run. Read the `$rosa` binding from ``AppleDocument/state`` in the Mac app, sync that value through your own service and have your iPhone app send the task through [Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity). Your app provides the sync and watchOS view. The package includes neither a Watch target nor a device transport.

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:Examples>
- <doc:Streaming>
- <doc:Components>

### Display an answer

- ``AppleDocument``
- ``AnswerView``
- ``AnswerMap``
- ``AnswerForm``

### Connect your app

- ``AppleCatalog``
- ``AppleTool``
- ``HostAction``
- ``CustomAction``
- ``NativeComponent``

### Work with Apple frameworks

- ``AppleDocument/annotate(_:)``
- ``AppleDocument/snapshotMaps()``
- ``AppleTool/maps()``

### Diagnose problems

- ``Issue``
- ``RegistrationError``
