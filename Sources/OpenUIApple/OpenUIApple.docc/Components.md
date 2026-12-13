# Component reference

Use these 52 signatures in your OpenUI Lang program. Arguments are positional.

## Choosing a component library

Use the Apple catalog when generating responses. The renderer uses the official OpenUI Lang parser. Component signatures belong to the selected library.

Stack arranges children in a row or column with a configurable gap. Buttons groups native buttons. TextContent renders selectable plain text in three sizes. The catalog omits web-specific wrapping, justification and Markdown styling. Form, Input, Select, Table and BarChart use the Apple signatures below.

## How the Apple catalog maps to the standard library

The [Solid registration list](https://github.com/MandalorianBatman/openui-solid/blob/main/packages/solid-ui/src/genui-lib/openuiLibrary.ts) contains 82 names, including child items and chart data types. This Apple catalog has 52. The two share 20 names. A shared name does not guarantee matching arguments. Generate from the Apple prompt and check the signatures below.

| Group | Shared names | No same-name Apple component |
| --- | --- | --- |
| Layout | Stack, Tabs, Accordion | TabItem, AccordionItem, Steps, StepsItem, Carousel, Separator, Modal |
| Content | Card, TextContent, ImageGallery | CardHeader, MarkDownRenderer, Callout, TextCallout, Image, ImageBlock, CodeBlock, InlineHeader |
| Tables | Table | Col, EditableTable |
| Charts (2D) | BarChart, LineChart, AreaChart | RadarChart, HorizontalBarChart, Series |
| Charts (1D) | PieChart | RadialChart, SingleStackedBarChart, Slice |
| Charts (Scatter) | None | ScatterChart, ScatterSeries, Point |
| Forms | Form, Input, TextArea, Select, DatePicker, Slider | FormControl, Label, SelectItem, CheckBoxGroup, CheckBoxItem, RadioGroup, RadioItem, SwitchGroup, SwitchItem, Chips, ChipItem, OptionCards, OptionCard |
| Buttons | Button, Buttons | IconButton |
| Data Display | None | TagBlock, Tag, Icon, EntityList, ListBlock, ListItem |
| Cards | Text | SnippetCardBlock, SnippetCardItem, OverviewCardBlock, OverviewCardItem, ContextCardBlock, ContextCardItem, CompositeCardBlock, CompositeCardItem, VisualCardBlock, VisualCardItem, BoldText, IconText, ImageText, ImageTextLarge, MetricIndicatorInline, MetricIndicatorWithStrikethrough |

For example, the standard library uses TabItem children. Apple Tabs accepts title and summary pairs plus a binding. Reuse the binding to change a chart or form outside the tab. A Series or Slice becomes native chart data. Use Divider for Separator, Badge for a single Tag and SuggestionChips for a single choice. The Apple table supports sorting and filtering. Inline table editing, scatter plots, Markdown, modal dialogs and nested tab content need a different component.

## Design a useful answer

Start with the choice the person needs to make. Use Comparison for two alternatives with shared attributes. Use RankedList when scores change with the weights. Bind the chosen name so changing the order keeps the same selection. The renderer sorts from high to low and preserves the order of ties.

Use a Timeline for an ordered sequence and Calendar for specific days. Multiple events can share a date. TreeView groups slash-separated paths and never opens a file. Accordion expands one section at a time. Citation shows text supplied to the model. Verify the quote against your own source before presenting it as evidence.

For ImageGallery, set ``AnswerView/galleryImages`` before display and tell the model which IDs it may use. The gallery never fetches a generated URL. For example, a museum app can register just two approved exhibits.

```swift
answer.galleryImages = ["m51": whirlpoolPhoto, "m16": pillarsPhoto]
```

Use short, distinct keys. A gallery accepts up to 12 images, Tabs up to eight titles and SuggestionChips up to 12 options. Other row collections accept up to 64 entries. Tree paths can be eight levels deep. The PDF export includes the text and selection, including collapsed source quotes. Use the native controls to change the choice.

Try the examples in <doc:Examples>. For example, change the number of posters during replay, then watch a setup fee revision change the break-even quantity without resetting the field.

## Start with a binding

Try this program in the inspector. The first text appears before the final statement arrives.

```
$n = 1
root = Stack([body, Metric("Copies", $n), actions], "column", "s")
body = TextContent("Prints", "large")
actions = Buttons([Button("Add", @Set($n, $n + 1))], "row")
```

## ImageGallery

Choose a host image by ID. Each row is [id, caption]. Use only IDs supplied by the host, never URLs. Try [Exhibit cover](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Exhibit-cover) in the playground.

```
ImageGallery(label: string, items: string[][], value: $binding<string>)
```

## Comparison

Choose one of two options. Rows are [attribute, first value, second value] strings. Bind the option name. Try [Print break-even](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Print-break-even) in the playground.

```
Comparison(label: string, options: string[], rows: string[][], value: $binding<string>)
```

## Timeline

Ordered milestones [unique time, title, detail]. Bind the time. Try [Show rundown](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Show-rundown) in the playground.

```
Timeline(label: string, items: string[][], value: $binding<string>)
```

## Accordion

Expandable [title, detail] sections. Bind one title or an empty string to collapse all. Try [Return options](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Return-options) in the playground.

```
Accordion(label: string, items: string[][], value: $binding<string>)
```

## Tabs

Switch between [title, summary] panels. Bind the active title and reuse it in other controls. Try [Rain plan](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Rain-plan) in the playground.

```
Tabs(label: string, items: string[][], value: $binding<string>)
```

## Citation

Expand an exact supplied quote. Pass the source name, page or section, quote and a Boolean binding. Try [Venue terms](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Venue-terms) in the playground.

```
Citation(source: string, locator: string, quote: string, value: $binding<boolean>)
```

## SuggestionChips

Choose a short next step. Bind one of the options. Confirm any external action with a separate button. Try [Study sprint](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Study-sprint) in the playground.

```
SuggestionChips(label: string, options: string[], value: $binding<string>)
```

## RankedList

Rank [name, numeric score, reason] rows highest first. Bind a name, not its position. Try [Train shortlist](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Train-shortlist) in the playground.

```
RankedList(label: string, items: any[][], value: $binding<string>)
```

## Calendar

Pick a YYYY-MM-DD day. Supply [date, event] rows, including repeated dates or an empty list. Try [Festival planner](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Festival-planner) in the playground.

```
Calendar(label: string, items: string[][], value: $binding<string>)
```

## TreeView

Browse [slash-separated path, detail] rows. Bind a complete path. Use unique leaf paths. Try [Release checklist](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Release-checklist) in the playground.

```
TreeView(label: string, items: string[][], value: $binding<string>)
```

## Stack

Native row or column with optional gap from none through 2xl. Try [Subscription audit](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Subscription-audit) in the playground.

```
Stack(children: Component[], direction: string, gap: string)
```

## Buttons

Button group, row by default. Try [Subscription audit](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Subscription-audit) in the playground.

```
Buttons(buttons: Button[], direction: string)
```

## TextContent

Selectable plain text with small, default or large sizing. Try [Meeting planner](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Meeting-planner) in the playground.

```
TextContent(text: string, size: string)
```

## Card

Vertical card. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Card(children: Component[])
```

## Form

Stack of editable controls. A name groups their values in host events. Try [Show rundown](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Show-rundown) in the playground.

```
Form(children: Component[], name: string)
```

## Row

Equal-width horizontal group. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Row(children: Component[])
```

## Column

Vertical group. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Column(children: Component[])
```

## SoundHeader

Audio title and subtitle. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
SoundHeader(text: string, label: string)
```

## Heading

Title and PDF bookmark. Try [Print break-even](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Print-break-even) in the playground.

```
Heading(text: string)
```

## Text

Selectable paragraph. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Text(text: string)
```

## Divider

Section separator. Try [Travel budget](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Travel-budget) in the playground.

```
Divider()
```

## Badge

Short status label. Try [Travel budget](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Travel-budget) in the playground.

```
Badge(text: string)
```

## Metric

A labelled value. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Metric(label: string, value: any)
```

## List

Bulleted items. Try [Return options](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Return-options) in the playground.

```
List(items: string[])
```

## Table

Searchable sortable rows matching header width. Try [Venue capacity](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Venue-capacity) in the playground.

```
Table(headers: string[], rows: any[][])
```

## Checkbox

Checkbox. Try [Volunteer sign-up](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Volunteer-sign-up) in the playground.

```
Checkbox(label: string, value: $binding<boolean>)
```

## Toggle

Switch. Try [Travel budget](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Travel-budget) in the playground.

```
Toggle(label: string, value: $binding<boolean>)
```

## Input

Text entry with optional validation object. Try [Print break-even](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Print-break-even) in the playground.

```
Input(label: string, value: $binding<string>, rules: object)
```

## Select

One of the options. Try [Volunteer sign-up](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Volunteer-sign-up) in the playground.

```
Select(label: string, options: string[], value: $binding<string>)
```

## Segmented

Short exclusive choices. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Segmented(label: string, options: string[], value: $binding<string>)
```

## DatePicker

Calendar day as YYYY-MM-DD. Try [Freelance invoice](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Freelance-invoice) in the playground.

```
DatePicker(label: string, value: $binding<string>)
```

## Radio

One of a few options, all visible. Try [Volunteer sign-up](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Volunteer-sign-up) in the playground.

```
Radio(label: string, options: string[], value: $binding<string>)
```

## TextArea

Multi-line text entry. Try [Volunteer sign-up](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Volunteer-sign-up) in the playground.

```
TextArea(label: string, value: $binding<string>)
```

## Signature

Signature pad. Value is the drawn strokes, [] until signed. Try [Volunteer sign-up](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Volunteer-sign-up) in the playground.

```
Signature(label: string, value: $binding<array>)
```

## Slider

Continuous numeric range. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Slider(label: string, min: number, max: number, value: $binding<number>)
```

## Stepper

Increment a number by one. Try [Travel budget](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Travel-budget) in the playground.

```
Stepper(label: string, min: number, max: number, value: $binding<number>)
```

## Button

Action permitted by the host. Try [Travel budget](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Travel-budget) in the playground.

```
Button(label: string, action: ActionExpression)
```

## Progress

Percentage from 0 to 100. Try [Kyoto trip pack](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Kyoto-trip-pack) in the playground.

```
Progress(value: number)
```

## BarChart

Bars per label. Values are numbers, or {series: numbers} for grouped bars. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
BarChart(labels: string[], values: number[]|object)
```

## LineChart

Trend across ordered labels. Values are numbers, or {series: numbers} for several lines. Try [Spending trend](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Spending-trend) in the playground.

```
LineChart(labels: string[], values: number[]|object)
```

## AreaChart

Stacked areas across ordered labels. Values are numbers or {series: numbers}. Try [Spending trend](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Spending-trend) in the playground.

```
AreaChart(labels: string[], values: number[]|object)
```

## PieChart

Share of a whole as a donut. Try [Spending trend](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Spending-trend) in the playground.

```
PieChart(labels: string[], values: number[])
```

## Gauge

Circular percentage from 0 to 100. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Gauge(label: string, value: number)
```

## Sparkline

Ordered numeric series. Try [Studio metrics](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Studio-metrics) in the playground.

```
Sparkline(label: string, values: number[])
```

## Highlight

Exact quote from the attached PDF to highlight, with a note. tone: info or warning. Try [Lease review](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Lease-review) in the playground.

```
Highlight(quote: string, note: string, tone: string)
```

## Stamp

Rubber stamp such as PAID or APPROVED. Empty text hides it. tone: positive, negative or neutral. Try [Freelance invoice](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Freelance-invoice) in the playground.

```
Stamp(text: string, tone: string)
```

## Watermark

Diagonal text on every printed page, such as DRAFT. Empty text hides it. Try [Expense report](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Expense-report) in the playground.

```
Watermark(text: string)
```

## PageBreak

Start a new printed page. Try [Kyoto trip pack](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Kyoto-trip-pack) in the playground.

```
PageBreak()
```

## Map

Points as [title, latitude, longitude]. Try [Pharmacy nearby](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Pharmacy-nearby) in the playground.

```
Map(pins: [string,number,number][])
```

## Route

Ordered stops. With a path of [latitude, longitude] points, draws that path; otherwise straight lines. Try [Kyoto trip pack](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Kyoto-trip-pack) in the playground.

```
Route(pins: [string,number,number][], path: [number,number][])
```

## Area

Circle of a radius in meters around a point. Try [Pharmacy nearby](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Pharmacy-nearby) in the playground.

```
Area(label: string, latitude: number, longitude: number, meters: number)
```

## LookAround

Street-level imagery of a place. Try [Apartment shortlist](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Apartment-shortlist) in the playground.

```
LookAround(label: string, latitude: number, longitude: number)
```

Use the [plain text prompt](https://ahmedfahim21.github.io/OpenUIApple/prompt.txt) with your model or copy it from the playground.
