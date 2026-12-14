# Component reference

Use these 55 signatures in your OpenUI Lang program. Arguments are positional.

## Choosing a component library

Use the Apple catalog when generating responses. The renderer uses the official OpenUI Lang parser. Component signatures belong to the selected library.

Stack arranges children in a row or column with a configurable gap. Buttons groups native buttons. TextContent renders selectable plain text in three sizes. The catalog omits web-specific wrapping, justification and Markdown styling. Form, Input, Select, Table and BarChart use the Apple signatures below.

## How the Apple catalog maps to the standard library

The [Solid registration list](https://github.com/MandalorianBatman/openui-solid/blob/main/packages/solid-ui/src/genui-lib/openuiLibrary.ts) contains 82 names, including child items and chart data types. The Apple catalog on main has 55. The two share 20 names. A shared name does not guarantee matching arguments. Generate from the Apple prompt and check the signatures below.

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

## Diagram

Vector drawing on a 600 by 240 canvas. Marks are [kind, color, coordinates...] with rect or ellipse x y w h, circle x y r, line x1 y1 x2 y2, polygon or polyline xy pairs, curve four xy pairs, text x y string. Colors ink, muted, paper, white, blue, teal, green, orange, indigo, pink, gray. Up to 128 marks. Try [Workshop plan](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Workshop-plan) in the playground.

```
Diagram(label: string, marks: any[][])
```

## Symbol

Accessible status with a semantic SF Symbol. Use calendar, clock, delivery, check, warning, book, location, chart, budget or ticket. Try [Café rehearsal](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Café-rehearsal) in the playground.

```
Symbol(name: string, label: string)
```

## Flashcard

Study prompt with hint and optional Boolean binding for the revealed side. Try [Café rehearsal](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Café-rehearsal) in the playground.

```
Flashcard(front: string, back: string, hint: string, value: $binding<boolean>)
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

Calendar day as YYYY-MM-DD. Try [Market countdown](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Market-countdown) in the playground.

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

Percentage from 0 to 100. Try [Dispatch ledger](https://ahmedfahim21.github.io/OpenUIApple/documentation/openuiapple/examples/#Dispatch-ledger) in the playground.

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

## Calculations on main

Use these 59 functions in expressions. The Apple catalog calls the list operation `@ToggleItem` because `Toggle` is a control. Remove null entries before using `@Stats` with a numeric array. The Swift implementation rejects them. See <doc:GettingStarted#Register-a-calculation> to add a domain rule.

- `@Append(list: any[], item: any) → any[]` Copy of the list with item added at the end
- `@Prepend(list: any[], item: any) → any[]` Copy of the list with item added at the start
- `@Concat(list: any[], more: any[]) → any[]` Joins two lists
- `@Remove(list: any[], field: string, value: any) → any[]` Copy without the items whose field equals value; field "" compares the items themselves
- `@RemoveAt(list: any[], index: number) → any[]` Copy without the item at index (0-based; negative counts from the end)
- `@Update(list: any[], field: string, value: any, setField: string, setValue: any) → any[]` Copy where items whose field equals value get setField set to setValue
- `@ToggleItem(list: any[], item: any) → any[]` Adds item if missing, removes it if present (a set of strings or numbers)
- `@Includes(list: any[] | string, item: any) → boolean` True if the list has item, or the text contains it
- `@Find(list: any[], field: string, value: any) → any` First item whose field equals value, or null
- `@IndexOf(list: any[], item: any) → number` Index of item in the list, or -1
- `@Take(list: any[], n: number) → any[]` The first n items; a negative n takes the last n
- `@Slice(list: any[] | string, start: number, end?: number) → any[] | string` Items, or characters of text, from start up to end (not included); negative counts from the end
- `@Unique(list: any[]) → any[]` Distinct items in first-seen order
- `@Reverse(list: any[]) → any[]` Copy in reverse order
- `@Range(start: number, end: number, step?: number) → number[]` Numbers from start up to end (not included) by step (default 1), e.g. @Range(0, 3) is [0, 1, 2]
- `@Pick(list: any[]) → any` A random item, or null for an empty list; draws anew each time, so call it inside @Set
- `@Shuffle(list: any[]) → any[]` Copy in random order; call it inside @Set
- `@Flatten(list: any[]) → any[]` One list from a list of lists, e.g. [[1, 2], [3]] is [1, 2, 3]
- `@Chunk(list: any[], size: number) → any[][]` The list cut into lists of size items, e.g. for weeks of 7 days or pages
- `@Pow(base: number, exponent: number) → number` base raised to exponent
- `@Sqrt(number: number) → number` Square root; null for a negative number
- `@Random(min: number, max: number, integer?: boolean) → number` Random number from min to max (integer true: a whole number, max included); draws anew each time, so call it inside @Set
- `@Clamp(number: number, min: number, max: number) → number` number kept between min and max
- `@Percent(part: number, total: number) → number` part / total * 100, e.g. @Percent(3, 4) is 75; 0 when total is 0
- `@Lerp(a: number, b: number, t: number) → number` The value a fraction t of the way from a to b
- `@Allocate(total: number, weights: number[], decimals?: number) → number[]` Splits total in proportion to weights, rounded to decimals (default 2), so the parts add up to exactly total, e.g. @Allocate(100, [1, 1, 1]) is [33.34, 33.33, 33.33]
- `@Payment(principal: number, rate: number, periods: number) → number` Payment per period that repays principal over periods at rate percent per period, e.g. a 30-year loan at 6% a year: @Payment(300000, 6 / 12, 360)
- `@Convert(value: number, from: string, to: string) → number` value from one unit to another: mm cm m km in ft yd mi; mg g kg oz lb st; ml l tsp tbsp floz cup pt qt gal (US); m/s km/h mph kn; m2 km2 ft2 ha acre; c f k
- `@Format(value: number, kind?: "number" | "currency" | "percent" | "compact", decimals?: number, currency?: string) → string` Number as text: "number" 12,345.6, "currency" $12,345.68 (currency is a code like "EUR"), "percent" 45 -> 45%, "compact" 1.2M ($1.2M with a currency)
- `@Join(list: any[], sep?: string, field?: string) → string` Joins the items (or their field) into text with sep (default ", "), skipping nulls
- `@Plural(n: number, word: string, plural?: string) → string` Count and word: @Plural(1, "guest") is "1 guest", 3 gives "3 guests"; plural defaults to word + "s"
- `@Pad(value: string | number, length: number, char?: string) → string` Pads the start of value to length with char (default "0"), e.g. 7 -> "07"
- `@Upper(text: string) → string` Text in upper case
- `@Lower(text: string) → string` Text in lower case
- `@Trim(text: string) → string` Text without spaces at the start and end
- `@Capitalize(text: string) → string` Each word with a capital first letter, e.g. "new york" is "New York"
- `@Split(text: string, sep?: string) → string[]` List of the parts of text between sep (default ","), each trimmed, empty parts dropped, e.g. @Split("a, b,,c") is ["a", "b", "c"]
- `@Replace(text: string, find: string, replacement: string) → string` Text with every find replaced by replacement
- `@Duration(seconds: number, style?: "short" | "clock") → string` Seconds as text: "short" 1h 20m, 4m 05s, 45s (default); "clock" 1:20:00, 4:05
- `@Default(value?: any, fallback: any) → any` value, or fallback when value is null, "" or not a number, e.g. an empty number input: @Default($weight, 0)
- `@MixColor(from: string, to: string, t: number) → string` The hex color a fraction t of the way from one hex color to another, e.g. @MixColor("#ffffff", "#0285ff", 0.5) for a heatmap or a tint
- `@Now() → string` The current date and time as an ISO string
- `@Today() → string` Today's date in the viewer's time zone, as "YYYY-MM-DD"
- `@FormatDate(date: string | number, style?: "date" | "short" | "long" | "weekday" | "month" | "time" | "datetime" | "iso") → string` A date as text: "date" Oct 9, 2026 (default), "short" Oct 9, "long" Friday, October 9, 2026, "weekday" Fri, "month" Oct 2026, "time" 9:30 PM, "datetime", "iso" 2026-10-09. Dates are "YYYY-MM-DD", ISO or a timestamp; "time" and "datetime" need a timestamp or an ISO date-time, as a plain date has no time
- `@AddDays(date: string | number, days: number) → string` The date days later (negative: earlier), as "YYYY-MM-DD"
- `@AddMonths(date: string | number, months: number) → string` The date months later (negative: earlier), kept within the month (Jan 31 + 1 is Feb 28), as "YYYY-MM-DD"; 12 months is a year
- `@DaysBetween(from: string | number, to: string | number) → number` Calendar days from one date to another (negative if to is earlier)
- `@MonthsBetween(from: string | number, to: string | number) → number` Whole months from one date to another (negative if to is earlier); @Floor(@MonthsBetween(birthday, @Today()) / 12) is an age
- `@StartOf(date: string | number, unit: "week" | "month" | "year") → string` First day of the date's "week" (Monday), "month" or "year", as "YYYY-MM-DD"
- `@GroupBy(rows: any[], key: string, field?: string, agg?: "sum" | "avg" | "count" | "min" | "max") → {key: string | number, value: number}[]` One row per distinct key, in first-seen order; value is agg of field (default "sum"), or the row count without a field
- `@Pivot(rows: any[], rowKey: string, colKey: string, field?: string, agg?: "sum" | "avg" | "count" | "min" | "max") → Record<string, string | number>[]` One row per rowKey value, under key, with a column per colKey value holding agg of field, for stacked or grouped charts
- `@Top(rows: any[], field: string, n: number, direction?: "desc" | "asc") → any[]` The n rows with the largest field ("asc": the smallest)
- `@Between(rows: any[], field: string, min?: any, max?: any) → any[]` Rows whose field is from min to max, both included; compares numbers, dates by day ("YYYY-MM-DD", ISO or a timestamp), or text. Leave min or max null for an open end
- `@Bucket(rows: any[], dateField: string, unit: "day" | "week" | "month", field?: string, agg?: "sum" | "avg" | "count" | "min" | "max") → {key: string | number, value: number}[]` Rows per day, week (from Monday) or month of dateField, in date order, empty periods 0 for sum and count; key is "YYYY-MM-DD", or "YYYY-MM" for months
- `@Cumulative(rows: any[], field: string) → any[]` Copy of the rows with field replaced by its running total (field "" for a list of numbers)
- `@MovingAvg(rows: any[], field: string, window: number) → any[]` Copy of the rows with field replaced by the average of its last window values (field "" for a list of numbers)
- `@Change(current: number, previous: number) → number` Percent change from previous to current, e.g. @Change(120, 100) is 20; null when previous is 0
- `@Histogram(values: number[], bins: number, min?: number, max?: number) → {key: string, value: number}[]` Counts numbers into equal-width bins as {key, value} rows: key is the bin's start, value the count; min and max fix the range, default the data's
- `@Stats(values: number[]) → {count: number, min: number, max: number, mean: number, median: number, stdev: number}` Summary of numbers, all zeros for an empty list
