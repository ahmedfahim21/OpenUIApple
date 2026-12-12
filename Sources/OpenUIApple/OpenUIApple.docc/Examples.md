# Explore the playground

Compare eight requests with the native interfaces they produce.

Each request below comes with a saved OpenUI Lang response. Run `swift run Playground` in the repository, select an example and press Command-I to compare the request, source and state. Press Command-R to replay the stream. These examples use local data.

In your app, give the model ``AppleCatalog/prompt`` and the request on your server, then stream the returned program to ``AppleDocument/consume(_:)``. Give the model verified data for facts such as prices, availability and coordinates.

## Studio metrics

“Compare this week’s podcast plays with the last 30 days. Which episodes lead?”

Change the reporting period to update all three metrics, the sparkline and the episode rankings. Drag the slider to test the gauge.

@Image(source: "Studio.png", alt: "The week view shows 12,480 listeners, listening trends and a goal slider.")

```
$range = "Week"
$goal = 80
root = Column([title, period, stats, plots, top])
title = SoundHeader("Listening room", $range == "Week" ? "Podcast analytics    ·    Last 7 days" : "Podcast analytics    ·    Last 30 days")
stats = Row([Card([listeners]), Card([minutes]), Card([downloads])])
listeners = Metric("Listeners", $range == "Week" ? "12,480" : "48,612")
minutes = Metric("Listening time", $range == "Week" ? "648 h" : "2,892 h")
downloads = Metric("Downloads", $range == "Week" ? "4,286" : "17,640")
plots = Row([Card([trend]), Card([meter, goal])])
trend = Sparkline("Plays over time", $range == "Week" ? [25, 38, 29, 52, 43, 69, 74] : [10, 27, 21, 38, 32, 49, 45, 32, 61, 57, 77, 83])
period = Segmented("", ["Week", "Month"], $range)
meter = Gauge("Listening goal", $goal)
goal = Slider("Progress", 0, 100, $goal)
top = Card([Text("Top episodes"), bars])
bars = BarChart(["Design notes", "After hours", "Field recordings"], $range == "Week" ? [428, 314, 163] : [1850, 1286, 914])
```

## Travel budget

“Four nights in Kyoto at $120 a night, plus an $85 rail pass. What if we stay longer?”

The renderer turns the assumptions into controls. Increase Nights from four to five and the total moves from $565 to $685. Turn off the rail pass and it drops to $600. The bars and total use the same bindings, so neither edit needs another model call.

@Image(source: "Travel.png", alt: "The request and OpenUI Lang source beside a $565 travel estimate with editable nights and rail pass.")

```
$days = 4
$rate = 120
$rail = true
$city = "Kyoto"
root = Column([banner, totals, options, cost, reset])
banner = Badge("JAPAN     /     SPRING TRIP")
totals = Row([Card([total]), Card([nights])])
total = Metric("Trip total · USD", ($days * $rate) + ($rail ? 85 : 0))
nights = Stepper("Nights in " + $city, 1, 14, $days)
options = Card([city, rate, Divider(), rail])
city = Segmented("City", ["Kyoto", "Osaka", "Nara"], $city)
rate = Slider("Nightly rate · USD", 50, 300, $rate)
rail = Toggle("Rail pass · $85", $rail)
cost = BarChart(["Stay", "Rail"], [$days * $rate, $rail ? 85 : 0])
reset = Button("Restore defaults", @Reset($days, $rate, $rail, $city))
```

## Trip checklist

“I booked the train for a weekend in Kyoto. Help me track the hotel and packing.”

Toggle a task while the later statements stream. Restore defaults returns all three fields to their declared values.

```
$tickets = true
$hotel = false
$bag = false
root = Card([title, date, tickets, hotel, bag, progress, clear])
title = Heading("A weekend in Kyoto")
date = Text("Friday – Sunday   ·   2 nights")
tickets = Checkbox("Book the train", $tickets)
hotel = Checkbox("Confirm the ryokan", $hotel)
bag = Checkbox("Pack a day bag", $bag)
progress = Progress(($tickets ? 34 : 0) + ($hotel ? 33 : 0) + ($bag ? 33 : 0))
clear = Button("Restore defaults", @Reset($tickets, $hotel, $bag))
```

## Registration form

“Make a studio visit form for Friday or Saturday. Let each visitor bring a guest.”

Choose Saturday and switch to PDFKit. Change the name to Mira and choose Apply Changes. The live summary reads Mira · Saturday. Export a copy for the visitor to complete in Preview. Edits to that file stay in the file.

[Download the editable PDF](https://ahmedfahim21.github.io/OpenUIApple/registration.pdf)

```
$name = "Kai"
$day = "Friday"
$guest = false
root = Form([title, name, day, guest, summary, reset])
title = Heading("Studio visit")
name = Input("Your name", $name, {required: true, minLength: 2})
day = Select("Visit day", ["Friday", "Saturday"], $day)
guest = Checkbox("Bring a guest", $guest)
summary = Text($name + "  ·  " + $day)
reset = Button("Start over", @Reset($name, $day, $guest))
```

## Monthly budget

“Compare my December spending with the budget. How much is left for food?”

Search the native table for Food. The row shows $380 spent against $400, leaving $20. Clear the search to compare categories again. Filtering leaves the chart and source data intact.

```
root = Card([title, chart, table])
title = Heading("December spending")
chart = BarChart(["Rent", "Food", "Transit"], [920, 380, 125])
table = Table(["Category", "Budget", "Spent"], [["Rent", "$920", "$920"], ["Food", "$400", "$380"], ["Transit", "$150", "$125"]])
```

## Walking tour

“Show me the Louvre, Pont Neuf and Notre-Dame in that order along the Seine.”

Switch to MapKit and zoom in on Pont Neuf to see which bank each stop is on. The list and pins come from the same answer. Lines connect supplied coordinates directly. They do not describe a walking route.

```
root = Card([title, places, stops])
title = Heading("Seine stops · direct connections")
places = Route([["Louvre", 48.8606, 2.3376], ["Pont Neuf", 48.857, 2.341], ["Notre-Dame", 48.853, 2.3499]])
stops = List(["Start at the Louvre", "Cross Pont Neuf", "Finish at Notre-Dame"])
```

## Study card

“Quiz me on stable sorting. Give me a hint before revealing the answer.”

Reveal the answer and inspect the Boolean state. The same button can hide the answer again.

```
$show = false
root = Card([question, hint, reveal])
question = Heading("What is a stable sort?")
hint = Text($show ? "Equal elements keep their original order." : "Think about equal elements.")
reveal = Button($show ? "Hide answer" : "Reveal answer", @Set($show, !$show))
```

## Print quote

“Quote four photo prints. Let me change the quantity before I save the estimate.”

Change four prints to six. The registered price handler supplies the new $7.50 total. Save quote is a separate action that stores the estimate in memory. The host owns the price calculation and no order is placed.

```
$copies = 4
quote = Query("price", {copies: $copies}, "Calculating…")
save = Mutation("saveQuote", {copies: $copies})
root = Column([title, Row([Card([count]), Card([total])]), submit, status])
title = Heading("Photo prints")
count = Stepper("Copies", 1, 20, $copies)
total = Metric("Estimated cost", quote)
submit = Button("Save quote", @Run(save))
status = Text(save.status == "success" ? save.data : "Saved quotes stay in this session.")
```
