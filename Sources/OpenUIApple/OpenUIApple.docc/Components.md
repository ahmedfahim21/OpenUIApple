# Component reference

Use these 42 signatures in your OpenUI Lang program. Arguments are positional.

## Choosing a component library

Use the Apple catalog when generating responses. The renderer uses the official OpenUI Lang parser. Component signatures belong to the selected library.

Stack supports children, row or column direction and gap. Buttons groups native buttons. TextContent renders selectable plain text in three sizes. Web layout options such as wrap and justify, Markdown styling and Tabs are outside this catalog. Form, Input, Select, Table and BarChart use the Apple signatures below.

Try this program in the inspector. The first text appears before the final statement arrives.

```
$n = 1
root = Stack([body, Metric("Copies", $n), actions], "column", "s")
body = TextContent("Prints", "large")
actions = Buttons([Button("Add", @Set($n, $n + 1))], "row")
```

## Stack

Native row or column with optional gap from none through 2xl.

```
Stack(children: Component[], direction: string, gap: string)
```

## Buttons

Button group, row by default.

```
Buttons(buttons: Button[], direction: string)
```

## TextContent

Selectable plain text with small, default or large sizing.

```
TextContent(text: string, size: string)
```

## Card

Vertical card.

```
Card(children: Component[])
```

## Form

Stack of editable controls. A name groups their values in host events.

```
Form(children: Component[], name: string)
```

## Row

Equal-width horizontal group.

```
Row(children: Component[])
```

## Column

Vertical group.

```
Column(children: Component[])
```

## SoundHeader

Audio title and subtitle.

```
SoundHeader(text: string, label: string)
```

## Heading

Title and PDF bookmark.

```
Heading(text: string)
```

## Text

Selectable paragraph.

```
Text(text: string)
```

## Divider

Section separator.

```
Divider()
```

## Badge

Short status label.

```
Badge(text: string)
```

## Metric

A labelled value.

```
Metric(label: string, value: any)
```

## List

Bulleted items.

```
List(items: string[])
```

## Table

Searchable sortable rows matching header width.

```
Table(headers: string[], rows: any[][])
```

## Checkbox

Checkbox.

```
Checkbox(label: string, value: $binding<boolean>)
```

## Toggle

Switch.

```
Toggle(label: string, value: $binding<boolean>)
```

## Input

Text entry with optional validation object.

```
Input(label: string, value: $binding<string>, rules: object)
```

## Select

One of the options.

```
Select(label: string, options: string[], value: $binding<string>)
```

## Segmented

Short exclusive choices.

```
Segmented(label: string, options: string[], value: $binding<string>)
```

## DatePicker

Calendar day as YYYY-MM-DD.

```
DatePicker(label: string, value: $binding<string>)
```

## Radio

One of a few options, all visible.

```
Radio(label: string, options: string[], value: $binding<string>)
```

## TextArea

Multi-line text entry.

```
TextArea(label: string, value: $binding<string>)
```

## Signature

Signature pad. Value is the drawn strokes, [] until signed.

```
Signature(label: string, value: $binding<array>)
```

## Slider

Continuous numeric range.

```
Slider(label: string, min: number, max: number, value: $binding<number>)
```

## Stepper

Increment a number by one.

```
Stepper(label: string, min: number, max: number, value: $binding<number>)
```

## Button

Action permitted by the host.

```
Button(label: string, action: ActionExpression)
```

## Progress

Percentage from 0 to 100.

```
Progress(value: number)
```

## BarChart

Bars per label. Values are numbers, or {series: numbers} for grouped bars.

```
BarChart(labels: string[], values: number[]|object)
```

## LineChart

Trend across ordered labels. Values are numbers, or {series: numbers} for several lines.

```
LineChart(labels: string[], values: number[]|object)
```

## AreaChart

Stacked areas across ordered labels. Values are numbers or {series: numbers}.

```
AreaChart(labels: string[], values: number[]|object)
```

## PieChart

Share of a whole as a donut.

```
PieChart(labels: string[], values: number[])
```

## Gauge

Circular percentage from 0 to 100.

```
Gauge(label: string, value: number)
```

## Sparkline

Ordered numeric series.

```
Sparkline(label: string, values: number[])
```

## Highlight

Exact quote from the attached PDF to highlight, with a note. tone: info or warning.

```
Highlight(quote: string, note: string, tone: string)
```

## Stamp

Rubber stamp such as PAID or APPROVED. Empty text hides it. tone: positive, negative or neutral.

```
Stamp(text: string, tone: string)
```

## Watermark

Diagonal text on every printed page, such as DRAFT. Empty text hides it.

```
Watermark(text: string)
```

## PageBreak

Start a new printed page.

```
PageBreak()
```

## Map

Points as [title, latitude, longitude].

```
Map(pins: [string,number,number][])
```

## Route

Ordered stops. With a path of [latitude, longitude] points, draws that path; otherwise straight lines.

```
Route(pins: [string,number,number][], path: [number,number][])
```

## Area

Circle of a radius in meters around a point.

```
Area(label: string, latitude: number, longitude: number, meters: number)
```

## LookAround

Street-level imagery of a place.

```
LookAround(label: string, latitude: number, longitude: number)
```

Use the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.
