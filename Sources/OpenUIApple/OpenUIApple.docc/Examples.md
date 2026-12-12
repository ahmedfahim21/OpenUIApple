# Explore the playground

Try 14 everyday requests and the native interfaces they produce.

## Overview

Each request comes with a saved OpenUI Lang response: an invoice to send, receipts to claim, a deposit to settle, a bill to split, a delivery route to drive. Run `swift run Playground` in the repository, select an example and press Command-I to see the request, the program, the live state and the last host event. Press Command-R to replay the stream.

The AppKit tab lists every example, because AppKit renders maps and documents too. The PDFKit tab lists the documents meant to be sent, and the MapKit tab lists the places and routes. Use `swift run Playground --pdfkit` or `swift run Playground --mapkit` to start on a tab. Requests and coordinates are local and no model key is needed. Map tiles need internet access.

The playground acts as the host app. It registers a `CopyToClipboard` action that really copies, and shows every other event, such as a follow-up request, without acting on it.

In your app, give the model ``AppleDocument/prompt`` and the request on your server, then stream the returned program to ``AppleDocument/consume(_:)``. Give the model verified data for facts such as prices, availability and coordinates.

## AppKit

### Studio metrics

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

### Travel budget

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

### Bill split

“Split December’s rent and bills between Maya, Leo and Sam. Maya has the bigger room.”

Raise the room premium to $400 and Maya’s share rises while Leo and Sam pay less. Send the split to see the event the host receives, with every amount in its context.

```
$rent = 2400
$power = 140
$internet = 60
$premium = 300
root = Column([Heading("December bills"), bills, shares, chart, send])
bills = Form([Slider("Rent", 1500, 4000, $rent), Stepper("Electricity", 0, 400, $power), Stepper("Internet", 0, 150, $internet), Slider("Bigger room premium", 0, 600, $premium)])
shared = ($rent - $premium + $power + $internet) / 3
maya = @Round(shared + $premium, 2)
each = @Round(shared, 2)
shares = Row([Card([Metric("Maya", "$" + maya)]), Card([Metric("Leo", "$" + each)]), Card([Metric("Sam", "$" + each)])])
chart = Card([Text("Who pays what"), BarChart(["Maya", "Leo", "Sam"], [maya, each, each])])
send = Button("Post the split to the flat chat", @ToAssistant("Post this split to our flat chat", {maya: maya, leo: each, sam: each}))
```

### Subscription audit

“List my subscriptions and show what I’d save in a year if I cancel some.”

Turn off the gym membership. The yearly saving jumps by $468 and the bars shrink. Copy the cancellation list to paste it into a reminder.

```
$music = true
$video = true
$cloud = true
$news = false
$gym = true
root = Column([Heading("Subscriptions"), Text("Turn off anything you no longer use."), services, totals, chart, copy])
services = Form([Toggle("Music · $10.99 a month", $music), Toggle("Video · $15.49 a month", $video), Toggle("Cloud storage · $2.99 a month", $cloud), Toggle("News · $4.99 a month", $news), Toggle("Gym · $39 a month", $gym)])
monthly = ($music ? 10.99 : 0) + ($video ? 15.49 : 0) + ($cloud ? 2.99 : 0) + ($news ? 4.99 : 0) + ($gym ? 39 : 0)
totals = Row([Card([Metric("Per month", "$" + @Round(monthly, 2))]), Card([Metric("Per year", "$" + @Round(monthly * 12, 2))]), Card([Metric("Saved per year", "$" + @Round((68.47 - monthly) * 12, 2))])])
chart = Card([Text("Monthly cost · USD"), BarChart(["Music", "Video", "Cloud", "News", "Gym"], [$music ? 10.99 : 0, $video ? 15.49 : 0, $cloud ? 2.99 : 0, $news ? 4.99 : 0, $gym ? 39 : 0])])
copy = Button("Copy the cancellation list", @CopyToClipboard("Cancel: " + ($music ? "" : "Music ") + ($video ? "" : "Video ") + ($cloud ? "" : "Cloud ") + ($news ? "" : "News ") + ($gym ? "" : "Gym")))
```

### Meeting planner

“Find a time for a one-hour call with teammates in London, Berlin and New York.”

At 15:00 in London everyone is working. Step to 16:00 and Berlin reaches 17:00, outside working hours, so the verdict changes. Draft the invite to see the times the host receives.

```
$hour = 15
root = Column([Heading("Find a meeting time"), Text("Working hours are 9:00 to 17:00 in every city."), pick, cities, verdict, invite])
pick = Form([Stepper("Start · London time", 0, 23, $hour)])
berlin = ($hour + 1) % 24
newYork = ($hour + 19) % 24
cities = Row([Card([Metric("London", $hour + ":00"), Badge($hour >= 9 && $hour < 17 ? "WORKING" : "OUTSIDE HOURS")]), Card([Metric("Berlin", berlin + ":00"), Badge(berlin >= 9 && berlin < 17 ? "WORKING" : "OUTSIDE HOURS")]), Card([Metric("New York", newYork + ":00"), Badge(newYork >= 9 && newYork < 17 ? "WORKING" : "OUTSIDE HOURS")])])
works = $hour >= 9 && $hour < 17 && berlin >= 9 && berlin < 17 && newYork >= 9 && newYork < 17
verdict = TextContent(works ? "Everyone is inside working hours." : "Someone is outside working hours. Try another start time.", "large")
invite = Button("Draft the calendar invite", @ToAssistant("Draft a one-hour invite at " + $hour + ":00 London time", {london: $hour, berlin: berlin, newYork: newYork}))
```

### Print quote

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

## PDFKit

### Freelance invoice

“Invoice Northwind for the website refresh: a $900 workshop, 12 design hours at $95 and a year of hosting. Add VAT.”

Raise the design hours to 16 and the line, subtotal and VAT update together. In PDFKit the same answer prints as an invoice with a ruled table and a totals block. Change the client there, apply the change and copy the summary.

```
$client = "Northwind Traders"
$due = "2027-01-15"
$hours = 12
$rate = 95
$vat = true
root = Column([header, details, lines, totals, actions])
header = Card([Badge("INVOICE  ·  INV-2041"), Heading("Website refresh"), Text("Lumen Studio  ·  12 Harbour Road, Bristol")])
details = Form([Input("Bill to", $client, {required: true}), DatePicker("Due", $due), Stepper("Design hours", 1, 40, $hours), Slider("Hourly rate · USD", 60, 160, $rate), Toggle("Add VAT at 20%", $vat)])
lines = Table(["Item", "Qty", "Rate", "Amount"], [["Discovery workshop", "1", "$900", "$900"], ["Design and build", $hours, "$" + $rate, "$" + $hours * $rate], ["Hosting, 12 months", "1", "$240", "$240"]])
subtotal = 900 + $hours * $rate + 240
vat = $vat ? @Round(subtotal * 0.2, 2) : 0
total = subtotal + vat
totals = Form([Metric("Subtotal", "$" + subtotal), Metric("VAT", "$" + vat), Metric("Amount due by " + $due, "$" + total)])
actions = Buttons([Button("Copy summary", @CopyToClipboard("INV-2041 · " + $client + " · $" + total + " due " + $due)), Button("Draft a payment reminder", @ToAssistant("Draft a friendly payment reminder", {invoice: "INV-2041", client: $client, total: total, due: $due}))])
```

### Expense report

“Turn my Mumbai client-visit receipts into an expense report I can submit.”

Turn off Include meals and the reimbursement drops by the two meal receipts. Check both approvals, then export the PDF: the table prints with amounts aligned on the right.

```
$employee = "Priya Nair"
$from = "2026-12-02"
$meals = true
$receipts = false
$approved = false
expenses = [{date: "Dec 2", item: "Flight Bengaluru to Mumbai", kind: "Travel", amount: 6420}, {date: "Dec 2", item: "Taxi to client office", kind: "Travel", amount: 780}, {date: "Dec 2", item: "Team lunch", kind: "Meals", amount: 2350}, {date: "Dec 3", item: "Hotel, one night", kind: "Lodging", amount: 8900}, {date: "Dec 3", item: "Dinner with client", kind: "Meals", amount: 3100}]
mealCost = @Sum(@Filter(expenses, "kind", "==", "Meals").amount)
claim = @Sum(expenses.amount) - ($meals ? 0 : mealCost)
root = Column([Heading("Expense report"), Text("Client visit · Mumbai · Project Atlas"), who, table, totals, checks, submit])
who = Form([Input("Employee", $employee, {required: true}), DatePicker("Trip start", $from), Toggle("Include meals", $meals)])
table = Table(["Date", "Item", "Category", "Amount"], @Each(expenses, "e", [e.date, e.item, e.kind, "₹" + e.amount]))
totals = Form([Metric("Receipts", "₹" + @Sum(expenses.amount)), Metric("Meals excluded", "₹" + ($meals ? 0 : mealCost)), Metric("To reimburse", "₹" + claim)])
checks = Form([Checkbox("Receipts attached", $receipts), Checkbox("Manager approved", $approved)])
submit = Button("Submit for reimbursement", @ToAssistant("Submit this expense report", {employee: $employee, total: claim, approved: $approved}))
```

### Move-out inspection

“Walk me through the move-out inspection for flat 4B and work out the deposit refund.”

Check Wall repair and uncheck All keys returned. The refund falls from $1,200 to $1,010. Export the PDF for the tenant to sign: every check and note becomes a fillable field.

```
$tenant = "Sam Okafor"
$date = "2027-01-31"
$walls = false
$carpet = false
$keys = true
$kitchen = true
$notes = ""
deductions = ($walls ? 150 : 0) + ($carpet ? 90 : 0) + ($keys ? 0 : 40) + ($kitchen ? 0 : 60)
root = Column([Heading("Move-out inspection"), Text("Flat 4B  ·  18 Elm Street  ·  Deposit held: $1,200"), who, Heading("Condition"), rooms, totals, notes])
who = Form([Input("Tenant", $tenant, {required: true}), DatePicker("Inspection date", $date)])
rooms = Form([Checkbox("Wall repair needed · $150", $walls), Checkbox("Carpet cleaning needed · $90", $carpet), Checkbox("All keys returned · otherwise $40", $keys), Checkbox("Kitchen left clean · otherwise $60", $kitchen)])
totals = Form([Metric("Deposit held", "$1200"), Metric("Deductions", "$" + deductions), Metric("Refund to tenant", "$" + (1200 - deductions))])
notes = Form([Input("Notes for the tenant", $notes)])
```

### Registration form

“Make a studio visit form for Friday or Saturday. Let each visitor bring a guest.”

In PDFKit, choose Saturday. Change the name to Mira and choose Apply Changes. The live summary reads Mira · Saturday. Export a copy for the visitor to complete in Preview. Edits to that file stay in the file.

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

### Trip checklist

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

## MapKit

### Walking tour

“Show me the Louvre, Pont Neuf and Notre-Dame in that order along the Seine.”

Switch to MapKit and zoom in on Pont Neuf to see which bank each stop is on. The list and pins come from the same answer. Lines connect supplied coordinates directly. They do not describe a walking route.

@Image(source: "WalkingTour.png", alt: "MapKit showing the Louvre, Pont Neuf and Notre-Dame as three pins along the Seine, with the map examples in the sidebar.")

```
root = Card([title, places, stops])
title = Heading("Seine stops · direct connections")
places = Route([["Louvre", 48.8606, 2.3376], ["Pont Neuf", 48.857, 2.341], ["Notre-Dame", 48.853, 2.3499]])
stops = List(["Start at the Louvre", "Cross Pont Neuf", "Finish at Notre-Dame"])
```

### Delivery run

“Plan today’s four Berlin deliveries for van 2 and let the driver tick them off.”

Tick Café Rosa and Bookshop Mitte. The progress bar and parcels left update, and the next customer in the message moves on. MapKit shows the same stops in driving order.

```
$rosa = false
$books = false
$clinic = false
$bakery = false
done = ($rosa ? 1 : 0) + ($books ? 1 : 0) + ($clinic ? 1 : 0) + ($bakery ? 1 : 0)
next = !$rosa ? "Café Rosa" : (!$books ? "Bookshop Mitte" : (!$clinic ? "Clinic Prenzlauer Berg" : (!$bakery ? "Bakery Wedding" : "nobody")))
root = Column([Heading("Today’s deliveries"), Text("Van 2  ·  leaves the Kreuzberg depot at 9:00"), route, stops, status, notify])
route = Route([["Depot Kreuzberg", 52.4986, 13.403], ["Café Rosa", 52.507, 13.4249], ["Bookshop Mitte", 52.5265, 13.4011], ["Clinic Prenzlauer Berg", 52.5395, 13.4246], ["Bakery Wedding", 52.5502, 13.3591]])
stops = Form([Checkbox("09:20  ·  Café Rosa  ·  3 parcels", $rosa), Checkbox("09:45  ·  Bookshop Mitte  ·  1 parcel", $books), Checkbox("10:10  ·  Clinic Prenzlauer Berg  ·  6 parcels", $clinic), Checkbox("10:40  ·  Bakery Wedding  ·  2 parcels", $bakery)])
status = Row([Card([Metric("Stops done", done + " of 4")]), Card([Metric("Parcels left", 12 - ($rosa ? 3 : 0) - ($books ? 1 : 0) - ($clinic ? 6 : 0) - ($bakery ? 2 : 0))]), Card([Progress(done * 25)])])
notify = Button("Message the next customer", @ToAssistant("Tell " + next + " the van is on its way", {stop: next, done: done}))
```

### Apartment shortlist

“Compare the three Amsterdam flats I saved, with rent, size and the trip to my office near Centraal.”

Choose Park studio and set office days to 20. Rent is lowest, but tram fares add $128 a month. Ask for a viewing to see the event the host receives.

```
$pick = "Canal flat"
$days = 12
root = Column([Heading("Apartment shortlist"), Text("Three saved flats near Amsterdam Centraal."), places, compare, choose, costs, viewing])
places = Map([["Canal flat · $1,950", 52.3738, 4.883], ["Park studio · $1,480", 52.358, 4.8686], ["Harbour loft · $2,200", 52.3842, 4.9026]])
compare = Table(["Flat", "Rent", "To the office", "Size"], [["Canal flat", "$1,950", "12 min by bike", "58 m²"], ["Park studio", "$1,480", "25 min by tram", "38 m²"], ["Harbour loft", "$2,200", "8 min on foot", "72 m²"]])
choose = Form([Segmented("Compare", ["Canal flat", "Park studio", "Harbour loft"], $pick), Stepper("Office days a month", 0, 23, $days)])
rent = $pick == "Canal flat" ? 1950 : ($pick == "Park studio" ? 1480 : 2200)
fares = $pick == "Park studio" ? $days * 6.4 : 0
costs = Row([Card([Metric("Rent", "$" + rent)]), Card([Metric("Commute", "$" + @Round(fares, 2))]), Card([Metric("Per month", "$" + @Round(rent + fares, 2))])])
viewing = Button("Ask the agent for a viewing", @ToAssistant("Request a viewing for the " + $pick, {flat: $pick, rent: rent}))
```
