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

- Explore an answer. Open <doc:Examples> to try 16 everyday requests, such as an invoice with a PAID stamp, a lease review or a delivery run with drive times, with the programs and native controls they produce. The sample Mac app replays saved responses without credentials, or switches to Live to generate each one with your model.
- Build a view. Follow <doc:GettingStarted> to install the package and show an interactive checklist in AppKit or SwiftUI.
- Connect a model. Stream with ``ChatCompletions`` from OpenUI Cloud or any OpenAI-compatible endpoint, use <doc:Components> to choose the right signatures, then follow <doc:Streaming> to deliver text and preserve edits.

## Conformance

The package runs the OpenUI Lang 1.0 conformance fixtures in its test suite. Programs stream through ``AppleDocument`` and interaction cases click and type into real AppKit controls. It passes 58 of 59 program cases and all 12 interaction cases. The remaining case, a plain list of actions used as data, fails in the reference parser the package depends on and is tracked as a known issue.

## Where the answer can go

### Explore the answer on Mac

In the playground, open Studio metrics and switch from Week to Month. The charts and totals change together. Press Command-I to inspect the program that connects them. Your macOS app can host the same controls with ``AppleDocument``.

@Image(source: "StudioMac.png", alt: "MacBook mockup with a native playground capture of the weekly listening dashboard.")

### Share a PDF with iPhone and iPad

Choose PDFKit, then Volunteer sign-up. The program turns the organizer’s request into a sheet with three shifts, a shirt size and space for a signature. Export the PDF and send it to a volunteer. They can open the file without installing your app.

@Image(source: "SignupDevices.png", alt: "iPad and iPhone simulator captures of the Riverside cleanup PDF in Safari, shown in device frames.")

Open the [same sign-up PDF](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf) in Safari. Both simulator captures show Alex Morgan’s Saturday morning shift. The renderer runs on the Mac. The phone and tablet display the exported file, and edits to a copy stay separate from the live ``AnswerForm``.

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

### Stream from a model

- ``ChatCompletions``
- ``AppleDocument/cloudPrompt``
- ``ModelError``

### Work with Apple frameworks

- ``AppleDocument/annotate(_:)``
- ``AppleDocument/snapshotMaps()``
- ``AppleTool/maps()``

### Diagnose problems

- ``Issue``
- ``RegistrationError``
