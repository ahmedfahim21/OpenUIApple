# Component reference

Use these 26 signatures in your OpenUI Lang program. Arguments are positional.

## Card

Vertical card.

```
Card(children: Component[])
```

## Form

Stack of editable controls.

```
Form(children: Component[])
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

Local @Set or @Reset.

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
