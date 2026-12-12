# Component reference

Use these 30 signatures in your OpenUI Lang program. Arguments are positional.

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

Nonnegative bars.

```
BarChart(labels: string[], values: number[])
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

## Map

Points as [title, latitude, longitude].

```
Map(pins: [string,number,number][])
```

## Route

Connect ordered points with straight lines.

```
Route(pins: [string,number,number][])
```

Use the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.
