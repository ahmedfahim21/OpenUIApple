# ``OpenUIApple``

Render streamed OpenUI Lang as native AppKit, PDFKit and MapKit interfaces on macOS.

@Metadata {
    @DisplayName("OpenUI Apple")
}

## Overview

Ask “What would an extra night in Kyoto cost?” and get more than a number: a stepper for nights, a switch for the rail pass, and a total that updates as you try plans.

@Image(source: "Travel.png", alt: "A $565 Kyoto estimate in the optional playground. The inspector shows the request, the program and the values behind the controls.")

Four nights at $120 plus an $85 pass is $565. Five nights is $685. Drop the pass and it’s $600. Every edit updates the chart and total on the Mac, with no new model request.

## How an answer becomes an interface

Your app tells the model which components it can use. The model streams back a short OpenUI Lang program: the controls, their values and how they relate.

@Image(source: "AnswerFlow.svg", alt: "AppleDocument receives OpenUI Lang and combines it with local edits for AppKit controls, MapKit locations and PDFKit forms.")

Keep one ``AppleDocument`` per answer. It renders each part as it arrives and keeps the person’s edits, so a traveler can change the nights before the chart appears.

Your app stays in charge: where the answer shows, what data it gets, and which actions a button may take. The same answer can be a sign-up sheet with a signature field, a lease with its risky clauses highlighted, or a walking route from Apple Maps.

## Choose a starting point

- Explore. <doc:Examples> has 16 everyday requests, from an invoice with a PAID stamp to a delivery run with drive times. The playground replays them offline, or generates them live with your model.
- Build. <doc:GettingStarted> installs the package and shows an interactive checklist in AppKit or SwiftUI.
- Connect a model. Stream with ``ChatCompletions`` from OpenUI Cloud or any OpenAI-compatible endpoint. <doc:Components> lists the signatures; <doc:Streaming> covers delivery and edits.

## Conformance

The test suite runs the OpenUI Lang 1.0 conformance fixtures through the real renderer. 58 of 59 program cases and all 12 interaction cases pass, clicked and typed into AppKit controls. The one failure, a plain list of actions used as data, is in the upstream parser and is tracked as a known issue.

## Where the answer can go

### Explore the answer on Mac

Open Studio metrics in the playground and switch from Week to Month. Charts and totals change together. Command-I shows the program behind them.

@Image(source: "StudioMac.png", alt: "MacBook mockup with a native playground capture of the weekly listening dashboard.")

### Share a PDF with iPhone and iPad

In PDFKit, open Volunteer sign-up: three shifts, a shirt size and a signature field. Export it and send it. Volunteers open it in Safari, no app needed.

@Image(source: "SignupDevices.png", alt: "iPad and iPhone simulator captures of the Riverside cleanup PDF in Safari, shown in device frames.")

Try the [same sign-up PDF](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf). The renderer runs on the Mac; phones and tablets get the exported file, and edits to a copy stay separate from the live ``AnswerForm``.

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
