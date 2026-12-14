# Explore the playground

Try 35 everyday requests and the native interfaces they produce.

## Overview

Use the main branch for Workshop plan, Café rehearsal, Market countdown, Dispatch ledger and Studio equipment. Start with <doc:GettingStarted#Plan-a-workshop> for the full PDF round trip. Dispatch ledger uses the host function in <doc:GettingStarted#Register-a-calculation>.

For progress rings, comparison bars, countdowns, lists and metrics, try the WidgetKit examples in <doc:GettingStarted#Choose-a-widget-layout>.

This 15-second recording uses scripted edits with the real controls and a saved model response.

@Video(source: "EditInPlace.mp4", poster: "OrderEdit.png", alt: "Typing 18 into a streaming print quote persists through a supplier update. Changing 28 meals to 31 in a PDF changes the Mac total to $452.")

Open Print break-even and press Command-R. Start typing 18 while the suppliers arrive. The saved patch changes the setup fee to $45. The press quote falls from $78 to $63. Digital stays at $72. Command-I shows the patch separately from the recorded answer. In Catering order, widen the window and close the inspector to see the PDF and AppKit together. Change 28 to 31 and choose Apply Changes. The Mac row updates to 31 meals at $12 each. The total changes from $416 to $452 and the highlight fades.

Each request comes with a saved OpenUI Lang response, and each shows something different: Swift Charts for a year of spending, a lease with its risky clauses highlighted, a sign-up sheet with a signature, an invoice that gets a PAID stamp, a printed trip pack with an Apple Maps image, and routes, drive times and nearby places from Apple Maps. Run `./scripts/playground.sh` in the repository, select an example and press Command-I to see the request, the program, the live state and the last host event. Press Command-R to replay the stream.

In PDFKit, edit shaded fields and choose Apply Changes to recalculate the document in place. Switch to AppKit for live controls and hand-drawn signatures. Select WidgetKit to choose metrics, ActivityKit to preview changing status, Charts to compare numeric columns or EventKit to check local times and save a calendar file. Quick Look opens a copy for review. Choose Edit in PDFKit to change the underlying answer. Each destination filters the sidebar to compatible examples. The PDFKit tab lists the documents meant to be sent, and the MapKit tab lists the places and routes. Use `./scripts/playground.sh --pdfkit` or `./scripts/playground.sh --mapkit` to start on a tab. Requests are local and no model key is needed. The map examples ask Apple Maps for places, directions and street views, so they need internet access.

The playground acts as the host app. CopyToClipboard writes to the clipboard. With a model configured, @ToAssistant opens an editable preview of the message and its explicit context. Choose Send to stream a new interface or Cancel to keep the current one. Without a model, inspect the event with Command-I. Links stay in the inspector.

In your app, give the model ``AppleDocument/prompt`` and the request on your server, then stream the returned program to ``AppleDocument/consume(_:)``. Give the model verified data for facts such as prices, availability and coordinates.

## AppKit

### Studio metrics

“Compare this week’s podcast plays with the last 30 days. Which episodes lead?”

With it: Last 7 days: 12,480 listeners, 648 hours listened, 4,286 downloads. Daily plays 25, 38, 29, 52, 43, 69, 74. Top episodes: Design notes 428 plays, After hours 314, Field recordings 163. Last 30 days: 48,612 listeners, 2,892 hours, 17,640 downloads. Plays every few days 10, 27, 21, 38, 32, 49, 45, 32, 61, 57, 77, 83. Top episodes: Design notes 1,850, After hours 1,286, Field recordings 914. My listening goal is 80% of last month.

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

With it: Staying at a ryokan in Kyoto. Osaka and Nara are options too. Rates run from about $50 to $300 a night. The rail pass is optional.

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

### Print break-even

“Should I pay per poster or book a press run? Let me type the quantity while you compare.”

With it: Digital costs $4 per poster. Press costs $60 setup plus $1 per poster. Start with 24 copies. The supplier later lowers the press setup to $45.

Press Replay and type 18 into Posters. The saved follow-up lowers setup from $60 to $45 without resetting your quantity. Select a supplier to inspect the quote.

@Image(source: "PressCompare.png", alt: "Digital and press quotes for 24 posters, with a quantity field and break-even point.")

```
$qty = "24"
root = Column([qty, title, suppliers, totals, verdict, graph])
qty = Input("Posters", $qty, {required: true, pattern: "^[1-9][0-9]{0,3}$"})
$shop = "Press"
title = Heading("Poster run")
setup = 60
count = $qty * 1
valid = count > 0 && count <= 9999 && count % 1 == 0
digital = valid ? count * 4 : 0
press = valid ? setup + count : 0
suppliers = Comparison("Choose a supplier", ["Digital", "Press"], [["Setup", "$0", "$" + setup], ["Each", "$4", "$1"], ["Order", "$" + digital, "$" + press]], $shop)
totals = Row([Card([Metric("Selected quote", valid ? "$" + ($shop == "Press" ? press : digital) : "Check quantity")]), Card([Metric("Break-even", setup / 3 + " posters")])])
verdict = Text(valid ? (digital == press ? "Either supplier costs the same." : (digital < press ? "Digital saves $" + (press - digital) : "Press saves $" + (digital - press))) : "Enter 1 to 9999 posters.")
graph = BarChart(["Digital", "Press"], [digital, press])
```

### Exhibit cover

“Help me choose a Hubble photo for the science club exhibition. Show the image and the question it invites.”

With it: Use ImageGallery with these local IDs. m51 is the face-on Whirlpool Galaxy, m104 is the nearly edge-on Sombrero Galaxy, m16 shows the Pillars of Creation in the Eagle Nebula. Let me copy the selected exhibit card.

Pick a thumbnail to change the exhibit question and the credit. Copy the caption for the selected photograph. All three photos are bundled for offline use.

@Image(source: "Exhibit.png", alt: "Three Hubble thumbnails and a question about the selected Whirlpool Galaxy.")

Hubble photographs · [M51](https://science.nasa.gov/image-detail/hubble_m51/) by NASA, ESA, S. Beckwith (STScI) and the Hubble Heritage Team (STScI/AURA). [M104](https://science.nasa.gov/image-detail/sombrero-galaxy-hubble/) by NASA and the Hubble Heritage Team (STScI/AURA). [M16](https://science.nasa.gov/image-detail/hubble-eaglenebula-browse/) by NASA, ESA, STScI and Jeff Hester (Arizona State University).

```
$photo = "m51"
root = Column([gallery, card, credit, copy])
gallery = ImageGallery("Choose a cover", [["m51", "Whirlpool Galaxy · M51"], ["m104", "Sombrero Galaxy · M104"], ["m16", "Pillars of Creation · M16"]], $photo)
question = $photo == "m51" ? "Can you trace both spiral arms?" : ($photo == "m104" ? "What makes this galaxy look like a hat?" : "Where does the light meet the dust?")
attribution = $photo == "m51" ? "NASA, ESA, S. Beckwith (STScI) and the Hubble Heritage Team (STScI/AURA)" : ($photo == "m104" ? "NASA and the Hubble Heritage Team (STScI/AURA)" : "NASA, ESA, STScI and Jeff Hester (Arizona State University)")
card = Heading(question)
credit = Text(attribution)
copy = Button("Copy exhibit card", @CopyToClipboard($photo + " · " + question + " · " + attribution))
```

### Show rundown

“Our concert starts late. How much time can we recover before the venue closes?”

With it: Doors 18:00, opener 18:30, headliner 19:00. The show ends at 20:45 with a 21:00 curfew. Delays can run up to 40 minutes. A 10-minute encore can be dropped.

Increase the delay to 22 minutes. Drop the encore to get back inside curfew. Pick a milestone to see the stage manager’s cue.

@Image(source: "Rundown.png", alt: "Milestone controls and the time remaining before curfew.")

```
$cue = "18:30"
$delay = 20
$encore = true
root = Column([schedule, next, controls, result])
schedule = Timeline("Original call sheet", [["18:00", "Doors", "Check admission desk"], ["18:30", "Opener", "Confirm microphones"], ["19:00", "Headliner", "Clear the stage"]], $cue)
next = Text("Cue to send · " + ($cue == "18:00" ? "Open the lobby" : ($cue == "18:30" ? "Start sound check" : "House lights down")))
controls = Form([Stepper("Delay in minutes", 0, 40, $delay), Toggle("Keep the encore", $encore)])
margin = 15 - $delay + ($encore ? 0 : 10)
result = Metric("21:00 curfew", margin >= 0 ? margin + " min to spare" : (0 - margin) + " min over")
```

### Return options

“I need to return a damaged lamp. Compare the return methods and prepare the right checklist.”

With it: Order L42. Pickup is free and needs a photo, serial number and original box. Drop-off needs a QR code and receipt. Postal return costs $8 and needs a printed label and tracking.

Expand a different method. The required items and return cost change together. Collapse the section to clear the choice.

@Image(source: "Returns.png", alt: "An expanded collection policy with a checklist for returning the lamp.")

```
$method = "Pickup"
root = Column([methods, fee, checklist])
methods = Accordion("Return L42", [["Pickup", "Free collection from your address. Repack the lamp in its original box."], ["Drop-off", "Show a QR code and receipt at the counter. No fee."], ["Post", "Pay $8 and keep the tracking receipt."]], $method)
fee = Metric("Return fee", $method == "" ? "Choose a method" : ($method == "Post" ? "$8" : "$0"))
checklist = List($method == "" ? ["Select a method above"] : ($method == "Pickup" ? ["Take a photo", "Record the serial number", "Find the original box"] : ($method == "Post" ? ["Print label", "Save tracking number"] : ["Get QR code", "Bring receipt"])))
```

### Rain plan

“Make two versions of our team outing and keep the group size when I switch plans.”

With it: 12 people, up to 24. The dry plan is a picnic at $14 per guest plus $40 for blankets. The rain plan is a cooking class at $22 each with a fixed $30 room fee. Budget $300.

Switch to Rain and add one guest. Check the budget, then switch back. Both plans use the same headcount.

@Image(source: "RainPlan.png", alt: "Rain and sun tabs share one headcount and a pair of cost bars.")

```
$weather = "Rain"
$people = 12
root = Column([plans, size, costs, chart, action])
plans = Tabs("Team outing", [["Sun", "Park picnic · $14 each plus $40 for blankets"], ["Rain", "Cooking class · $22 each plus $30 room hire"]], $weather)
size = Stepper("Guests", 1, 24, $people)
sun = $people * 14 + 40
rain = $people * 22 + 30
total = $weather == "Sun" ? sun : rain
costs = Row([Card([Metric("Total", "$" + total)]), Card([Metric("Budget", total > 300 ? "$" + (total - 300) + " over" : "$" + (300 - total) + " left")])])
chart = BarChart(["Picnic", "Class"], [sun, rain])
action = Button("Draft invitation", @ToAssistant("Draft the team invitation and include what everyone should bring.", {plan: $weather == "Sun" ? "Park picnic" : "Cooking class", people: $people, totalUSD: total}))
```

### Venue terms

“How much of our venue deposit can we get back? Show the wording behind the answer.”

With it: Illustrative venue agreement, page 3, section 4. Exact text: Cancellations at least 14 days before the event receive the full deposit. Later cancellations receive half. Deposit $600. Start at 12 days.

Move from 12 to 14 days and check the refund. Expand the citation to inspect the supplied clause. It stays in the PDF even when collapsed.

@Image(source: "VenueTerms.png", alt: "The refund and the quoted cancellation clause on page three.")

```
$days = 12
$show = true
root = Column([title, change, amounts, evidence])
title = Heading("Venue cancellation")
change = Stepper("Days before the event", 0, 30, $days)
refund = $days >= 14 ? 600 : 300
amounts = Row([Card([Metric("Refund", "$" + refund)]), Card([Metric("Retained", "$" + (600 - refund))])])
evidence = Citation("Sample venue agreement", "Page 3 · §4", "Cancellations at least 14 days before the event receive the full deposit. Later cancellations receive half.", $show)
```

### Study sprint

“I have a short break before my algorithms interview. Let me choose what to practise and ask for a targeted exercise.”

With it: Topics: Trees, Graphs and Sorting. I have 5 to 30 minutes. Start with 15 minutes and Graphs. Show a preparation goal before requesting an exercise.

Choose Trees and change the time. Review the exercise request with your model configured, or inspect the event offline with Command-I.

@Image(source: "Sprint.png", alt: "Topic suggestions and a timed practice prompt.")

```
$topic = "Graphs"
$minutes = 15
root = Column([topics, time, task, ask])
topics = SuggestionChips("Choose a topic", ["Trees", "Graphs", "Sorting"], $topic)
time = Stepper("Minutes available", 5, 30, $minutes)
goal = $topic == "Graphs" ? "Trace a breadth-first traversal" : ($topic == "Trees" ? "Find the height of a binary tree" : "Merge two sorted runs")
task = Card([Heading(goal), Text($minutes < 15 ? "Start with a three-item example." : "Trace an example and explain the running time.")])
ask = Button("Build my exercise", @ToAssistant("Give me an interactive practice problem with hints. Keep the solution hidden until I ask.", {topic: $topic, goal: goal, minutes: $minutes}))
```

### Train shortlist

“Rank these trains by price and speed. Let me change which matters most and keep my chosen train selected.”

With it: Express $70 in 80 minutes, Regional $40 in 120 minutes, Local $25 in 160 minutes. Give one penalty point per dollar and an adjustable 0 to 2 points per minute. Start at 0.5.

Turn the time penalty down to zero. Local moves up and Regional stays selected. Choose another service to copy its departure brief.

@Image(source: "Trains.png", alt: "Train scores, travel times and the chosen fare.")

```
$train = "Regional"
$weight = 0.5
root = Column([weight, ranks, fare, copy])
weight = Slider("Penalty points per minute", 0, 2, $weight)
ranks = RankedList("Score = 400 minus fare and time penalties", [["Express", @Round(330 - 80 * $weight, 1), "$70 · 80 minutes"], ["Regional", @Round(360 - 120 * $weight, 1), "$40 · 120 minutes"], ["Local", @Round(375 - 160 * $weight, 1), "$25 · 160 minutes"]], $train)
brief = $train == "Express" ? "$70 · 80 min" : ($train == "Regional" ? "$40 · 120 min" : "$25 · 160 min")
fare = Metric("Chosen service", $train + " · " + brief)
copy = Button("Copy trip details", @CopyToClipboard($train + " · " + brief))
```

### Festival planner

“Show our festival schedule by day. Can I make the evening train?”

With it: 14 May 2027 has a 10:00 workshop and 16:30 screening ending at 18:00. On 15 May the closing show ends at 20:00. Train at 19:30, station 30 minutes away. Start on May 14.

Choose May 15 to see why the return train is too early. Choose an unlisted date to see the empty agenda.

@Image(source: "Festival.png", alt: "May calendar and a two-event agenda beside it.")

```
$day = "2027-05-14"
root = Column([schedule, train, note])
schedule = Calendar("Festival · May 2027", [["2027-05-14", "10:00 · Animation workshop"], ["2027-05-14", "16:30–18:00 · Screening"], ["2027-05-15", "20:00 · Closing show ends"]], $day)
train = Metric("19:30 train", $day == "2027-05-14" ? "60 minutes to spare" : ($day == "2027-05-15" ? "Find a later train" : "No festival events"))
note = Text("Allow 30 minutes to reach the station.")
```

### Release checklist

“Turn my release notes into a browsable handoff. Who owns each task and what should I ask them?”

With it: Mac/Build/Signing belongs to Noor, verify the signature. Mac/Build/Archive belongs to Isha, upload the archive. Web/Docs belongs to Omar, check the install guide. Web/Testing belongs to Rina, run the smoke tests.

Collapse Mac, choose Web → Docs and copy the request. These are task paths from the notes. The app never reads your filesystem.

@Image(source: "ReleaseTree.png", alt: "Grouped Mac and web tasks with the selected owner.")

```
$task = "Mac/Build/Signing"
root = Column([tree, owner, copy])
tree = TreeView("Release tasks", [["Mac/Build/Signing", "Verify the signature"], ["Mac/Build/Archive", "Upload the archive"], ["Web/Docs", "Check the install guide"], ["Web/Testing", "Run the smoke tests"]], $task)
person = $task == "Mac/Build/Signing" ? "Noor" : ($task == "Mac/Build/Archive" ? "Isha" : ($task == "Web/Docs" ? "Omar" : "Rina"))
owner = Metric("Owner", person)
copy = Button("Copy handoff", @CopyToClipboard(person + ", please confirm " + $task))
```

### Spending trend

“Am I over budget this year? Show where the money went and what trimming groceries would save.”

With it: Monthly budget $3,000. Spending Jan to Jun: $2,840, $3,120, $2,950, $3,410, $3,060, $3,380. Housing is $1,500 every month. Groceries: 620, 700, 650, 810, 690, 760. Travel: 180, 300, 160, 420, 220, 380. Everything else: 540, 620, 640, 680, 650, 740.

Compare the two lines: spending crossed the $3,000 budget in February, April, May and June. Drag Trim groceries to 20% and the saving by December updates. The stacked areas and the donut use the same months.

@Image(source: "Spending.png", alt: "A line chart compares spending to the monthly budget above a breakdown by category.")

```
$trim = 10
spent = 18760
budget = 18000
root = Column([Heading("Spending this year"), Text("Household budget, January to June."), totals, Card([Text("Monthly spending against budget"), trend]), Card([Text("By category"), mix]), Row([Card([Text("Where it went"), share]), Card([plan])])])
totals = Row([Card([Metric("Spent", "$" + spent)]), Card([Metric("Budget", "$" + budget)]), Card([Metric(spent > budget ? "Over budget" : "Left", "$" + (spent > budget ? spent - budget : budget - spent))])])
trend = LineChart(["Jan", "Feb", "Mar", "Apr", "May", "Jun"], {Spent: [2840, 3120, 2950, 3410, 3060, 3380], Budget: [3000, 3000, 3000, 3000, 3000, 3000]})
mix = AreaChart(["Jan", "Feb", "Mar", "Apr", "May", "Jun"], {Housing: [1500, 1500, 1500, 1500, 1500, 1500], Groceries: [620, 700, 650, 810, 690, 760], Travel: [180, 300, 160, 420, 220, 380], Other: [540, 620, 640, 680, 650, 740]})
share = PieChart(["Housing", "Groceries", "Travel", "Other"], [9000, 4230, 1660, 3870])
plan = Form([Slider("Trim groceries by %", 0, 30, $trim), Metric("Saved by December", "$" + @Round(4230 * $trim / 100, 0))])
```

### Bill split

“Split December’s rent and bills between Maya, Leo and Sam. Maya has the bigger room.”

With it: Rent $2,400, electricity $140, internet $60. Maya pays a $300 premium for the bigger room; the rest is shared equally. Help me draft a message explaining the split to my flatmates.

Raise the room premium to $400. Maya’s slice of the donut grows while Leo and Sam pay less. Choose Draft a message to review the amounts before asking your model for a reply.

@Image(source: "Split.png", alt: "Rent and bills split between three roommates with a slider for the larger room.")

```
$rent = 2400
$power = 140
$internet = 60
$premium = 300
root = Column([Heading("December bills"), bills, shares, chart, send])
bills = Form([Slider("Rent", 1500, 4000, $rent), Stepper("Electricity", 0, 400, $power), Stepper("Internet", 0, 150, $internet), Slider("Bigger room premium", 0, 600, $premium)])
shared = ($rent - $premium + $power + $internet) / 3
each = @Round(shared, 2)
maya = @Round($rent + $power + $internet - 2 * each, 2)
shares = Row([Card([Metric("Maya", "$" + maya)]), Card([Metric("Leo", "$" + each)]), Card([Metric("Sam", "$" + each)])])
chart = Card([Text("Who pays what"), PieChart(["Maya", "Leo", "Sam"], [maya, each, each])])
send = Button("Draft a message", @ToAssistant("Draft a short note explaining the December bill split in USD. Include the larger room premium and each share.", {rent: $rent, electricity: $power, internet: $internet, premium: $premium, maya: maya, leo: each, sam: each}))
```

### Subscription audit

“Can I get my subscriptions under $50 a month? Let me try cuts and compare the yearly savings.”

With it: Music $10.99, video $15.49, cloud storage $2.99 and gym $39 monthly. I already cancelled news. Let me adjust the budget and copy only the new cancellations.

Turn off Gym. The remaining services cost $29.47 a month and save $468 a year. Try a different cap or ask for another combination that keeps the gym.

@Image(source: "Subscriptions.png", alt: "A $50 monthly cap, four subscription switches and a plan that updates with each choice.")

```
$cap = 50
$music = true
$video = true
$cloud = true
$gym = true
root = Stack([title, budget, totals, services, chart, review, actions], "column", "s")
title = Heading("Subscription audit")
budget = Slider("Monthly cap · USD", 20, 80, $cap)
cents = ($music ? 1099 : 0) + ($video ? 1549 : 0) + ($cloud ? 299 : 0) + ($gym ? 3900 : 0)
gap = @Round($cap * 100 - cents, 0)
totals = Row([Card([Metric("Monthly cost", "$" + cents / 100)]), Card([Metric("Saved per year", "$" + (6847 - cents) * 12 / 100)]), Card([Metric("Budget", gap < 0 ? "$" + (0 - gap) / 100 + " over" : "$" + gap / 100 + " left")])])
services = Form([Toggle("Music · $10.99", $music), Toggle("Video · $15.49", $video), Toggle("Cloud storage · $2.99", $cloud), Toggle("Gym · $39", $gym)])
chart = BarChart(["Music", "Video", "Cloud", "Gym"], [$music ? 10.99 : 0, $video ? 15.49 : 0, $cloud ? 2.99 : 0, $gym ? 39 : 0])
cuts = ($music ? "" : " Music") + ($video ? "" : " Video") + ($cloud ? "" : " Cloud storage") + ($gym ? "" : " Gym")
plan = cuts == "" ? "Keep all four subscriptions" : "Cancel:" + cuts
review = List([plan, $cap < 39 ? "The gym alone exceeds this budget." : (gap < 0 ? "Try turning off a service to close the gap." : "This plan fits your monthly cap.")])
actions = Buttons([copy, alternative, reset])
copy = Button("Copy plan", @CopyToClipboard(plan))
alternative = Button("Keep the gym", @ToAssistant("Find the fewest cuts to keep the gym within my monthly cap in USD. Compare with my current plan and flag an impossible cap.", {cap: $cap, cuts: cuts, gym: 39, music: 10.99, video: 15.49, cloud: 2.99}))
reset = Button("Reset", @Reset($cap, $music, $video, $cloud, $gym))
```

### Meeting planner

“Find a time for a one-hour call with teammates in London, Berlin and New York.”

With it: Working hours are 9:00 to 17:00 local time. Berlin is one hour ahead of London and New York five hours behind. I want to send a calendar invite once we pick a time.

At 15:00 in London everyone is working. Step to 16:00 and Berlin reaches 17:00, outside working hours, so the verdict changes. Draft the invite to see the times the host receives.

@Image(source: "Meeting.png", alt: "Three local times for the same call and a summary of working hours.")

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

With it: Your app prices prints through the price query and saves estimates with the saveQuote mutation, both taking the number of copies.

Change four prints to six. The registered price handler supplies the new $7.50 total. Save quote is a separate action that stores the estimate in memory. The host owns the price calculation and no order is placed.

@Image(source: "Print.png", alt: "Four copies cost $5.00. The inspector shows the quantity behind the stepper.")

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

### Venue capacity

“We have 120 seats and 96 confirmed guests. How many walk-ins can we admit?”

With it: Rooftop screening at 19:00. Crew of 4 also take seats. Walk-ins can range from 0 to 16; crew from 0 to 8.

Change the walk-in count. In Use answer, preview a widget with remaining seats and attendance.

@Image(source: "Venue.png", alt: "Seats left and attendance change with walk-ins and crew. A gauge shows the share of the room in use.")

```
$hour = 19
$extra = 8
$crew = 4
used = 96 + $extra + $crew
free = 120 - used
root = Column([Heading("Rooftop screenings"), Text("19:00 · 120 seats · 96 confirmed guests"), Row([Card([Metric("Seats left", free)]), Card([Metric("Attendance", used)])]), Card([Gauge("Capacity", @Round(used * 100 / 120, 0)), Stepper("Walk-ins", 0, 16, $extra), Stepper("Crew", 0, 8, $crew)]), Table(["Group", "Seats"], [["Confirmed", 96], ["Walk-ins", $extra], ["Crew", $crew]])])
```

### Coffee stock

“We sell 64 cups a day at 18 grams per cup. How much coffee should I order for the weekend?”

With it: Coffee comes in 1 kg bags and there's no stock on hand. The weekend is 3 trading days. Each cup also needs a cup and a lid.

Adjust demand or the number of trading days. Save the supply table as CSV for Numbers or export the daily demand as a widget.

@Image(source: "Coffee.png", alt: "Three days at 64 cups per day require four whole bags and 192 cups.")

```
$cups = 64
$days = 3
beans = $cups * 18 * $days
bags = (beans + 999 - ((beans + 999) % 1000)) / 1000
root = Column([Heading("Weekend coffee order"), Text("18 g per cup · 1 kg bags · no stock on hand"), Row([Card([Metric("Bags to order", bags)]), Card([Metric("Coffee needed", beans + " g")])]), Card([Slider("Cups per day", 20, 160, $cups), Stepper("Trading days", 1, 7, $days)]), Table(["Supply", "Quantity", "Unit"], [["Coffee", bags, "kg bags"], ["Cups", $cups * $days, "each"], ["Lids", $cups * $days, "each"]])])
```

### Café rehearsal

“Help me practise ordering at a café in Paris. Let me check the answer before moving on, and save the phrases I need to repeat.”

With it: Espresso please → Un café, s’il vous plaît. The bill please → L’addition, s’il vous plaît. Can I pay by card? → Je peux payer par carte ?

Reveal the French, then mark a phrase for review. Save a checkpoint from Use answer and restore your revision list later in this session.

@Image(source: "Rehearsal.png", alt: "An English café order with a hint, a reveal button and a review queue.")

```
$i = 0
$flip = false
$review = []
questions = ["An espresso, please.", "The bill, please.", "Can I pay by card?"]
answers = ["Un café, s’il vous plaît.", "L’addition, s’il vous plaît.", "Je peux payer par carte ?"]
hints = ["Start with Un…", "Start with L’…", "Start with Je peux…"]
front = @First(@Slice(questions, $i))
back = @First(@Slice(answers, $i))
root = Column([status, phrase, actions, list])
status = Symbol("book", "Paris café   ·   Phrase " + ($i + 1) + " of 3")
phrase = Flashcard(front, back, @First(@Slice(hints, $i)), $flip)
actions = Buttons([Button(@Includes($review, front) ? "Remove from review" : "Practise again", @Set($review, @ToggleItem($review, front))), Button("Next phrase", Action([@Set($flip, false), @Set($i, ($i + 1) % 3)]))])
list = Card([Metric("Review queue", @Count($review)), Text(@Count($review) == 0 ? "Flag any phrase you want to repeat." : @Join($review, "   •   "))])
```

### Dispatch ledger

“Which orders are still waiting for dispatch? I need a searchable packing list and a count for the evening shift.”

With it: Synthetic run of 2,000 consecutive order numbers from 1001 to 3000. The first 1,640 parcels are out. Each of four lanes takes every fourth order. Cartons hold 12 parcels.

Filter the table for 3000, then sort by lane. Increase the dispatched count and see the remaining order IDs and carton count change. CSV includes the full remaining workload.

@Image(source: "Dispatch.png", alt: "A searchable shift ledger with 360 parcels waiting and 30 cartons needed.")

```
$sent = 1640
remaining = 2000 - @Round($sent, 0)
ids = @Range(1001 + @Round($sent, 0), 3001)
root = Column([status, summary, progress, controls, ledger])
status = Symbol("delivery", "Evening dispatch   ·   2,000 parcels")
summary = Row([Card([Metric("Waiting", remaining)]), Card([Metric("Cartons needed", @Cartons(remaining, 12))])])
progress = Progress(@Percent(@Round($sent, 0), 2000))
controls = Slider("Dispatched", 0, 2000, $sent)
ledger = Table(["Order", "Lane", "Status"], @Each(ids, "n", ["PK-" + n, 1 + (n - 1001) % 4, "Waiting"]))
```

### Market countdown

“Plan the print deadline, packing day and opening shift for our street market. What changes if the printer needs a longer lead time?”

With it: The market opens May 16, 2027. Print takes ten calendar days. Allow two days after printing for packing. Doors open at 10:00 local time.

Change the opening day and lead time. The deadlines move together. Select WidgetKit for the countdown or EventKit for an unsaved opening shift.

@Image(source: "Market.png", alt: "A May 16 market opening moves the artwork deadline to May 4 and packing to May 14.")

```
$day = "2027-05-16"
$lead = 10
$hour = 10
printDay = @AddDays($day, 0 - $lead - 2)
packDay = @AddDays($day, -2)
root = Column([title, controls, summary, dates])
title = Symbol("calendar", "Market day   ·   " + @FormatDate($day, "long"))
controls = Form([DatePicker("Opening day", $day), Stepper("Print lead time in days", 1, 30, $lead), Stepper("Opening hour", 6, 18, $hour)])
summary = Row([Card([Metric("Send to print", @FormatDate(printDay, "short"))]), Card([Metric("Days to opening", @DaysBetween(@Today(), $day))])])
dates = Table(["Milestone", "Date"], [["Artwork deadline", printDay], ["Pack stock", packDay], ["Open market", $day]])
```

### Studio equipment

“Compare three repayment terms for a workshop printer. How much extra does the lowest monthly payment cost?”

With it: Example printer costs $6,000. We have $1,200 available up front. Compare 12, 24 and 36 payments at 6% annual interest, compounded monthly, without fees.

Move the deposit and compare monthly cost with total interest. In Charts, switch between the two columns to see how the decision reverses.

@Image(source: "Equipment.png", alt: "Three repayment schedules reveal how monthly payments fall while total interest rises.")

```
$deposit = 1200
balance = 6000 - $deposit
terms = [12,24,36]
payment = @Payment(balance, 6 / 12, 36)
extra = payment * 36 - @Payment(balance, 6 / 12, 12) * 12
root = Column([title, cash, summary, comparison, graph])
title = Symbol("budget", "Printer financing   ·   $6,000 at 6% APR")
cash = Slider("Deposit in USD", 0, 5000, $deposit)
summary = Row([Card([Metric("36 months · monthly", @Format(payment, "currency", 2, "USD"))]), Card([Metric("Extra vs 12 months", @Format(extra, "currency", 2, "USD"))])])
comparison = Table(["Term", "Monthly USD", "Interest USD"], @Each(terms, "n", [n + " months", @Round(@Payment(balance, 0.5, n), 2), @Round(@Payment(balance, 0.5, n) * n - balance, 2)]))
graph = Card([Text("Interest paid by term"), BarChart(["12 months","24 months","36 months"], @Each(terms, "n", @Round(@Payment(balance, 0.5, n) * n - balance, 2)))])
```

## PDFKit

### Freelance invoice

“Invoice Northwind for the website refresh: a $900 workshop, 12 design hours at $95 and a year of hosting. Add VAT.”

With it: From Lumen Studio, 12 Harbour Road, Bristol, invoice INV-2041. Bill Northwind Traders, due 15 January 2027. Hosting is $240 a year. VAT is 20%. Mark it paid when the payment arrives, and let me copy a one-line summary.

In PDFKit, enter 16 design hours and choose Apply Changes to update the subtotal and VAT. Turn on Payment received and a PAID stamp lands on the invoice. In PDFKit it prints with a ruled table, a totals block and the stamp.

@Image(source: "Invoice.png", alt: "An invoice for Northwind with a VAT checkbox and itemized total.")

```
$client = "Northwind Traders"
$due = "2027-01-15"
$hours = 12
$rate = 95
$vat = true
$paid = false
root = Column([header, details, lines, totals, actions])
header = Card([Badge("INVOICE  ·  INV-2041"), Heading("Website refresh"), Text("Lumen Studio  ·  12 Harbour Road, Bristol"), Stamp($paid ? "Paid" : "", "positive")])
details = Form([Input("Bill to", $client, {required: true}), DatePicker("Due", $due), Stepper("Design hours", 1, 40, $hours), Slider("Hourly rate · USD", 60, 160, $rate), Toggle("Add VAT at 20%", $vat), Toggle("Payment received", $paid)])
lines = Table(["Item", "Qty", "Rate", "Amount"], [["Discovery workshop", "1", "$900", "$900"], ["Design and build", $hours, "$" + $rate, "$" + $hours * $rate], ["Hosting, 12 months", "1", "$240", "$240"]])
subtotal = 900 + $hours * $rate + 240
vat = $vat ? @Round(subtotal * 0.2, 2) : 0
total = subtotal + vat
totals = Form([Metric("Subtotal", "$" + subtotal), Metric("VAT", "$" + vat), Metric("Amount due by " + $due, "$" + total)])
actions = Buttons([Button("Copy summary", @CopyToClipboard("INV-2041 · " + $client + " · $" + total + " due " + $due)), Button("Draft a payment reminder", @ToAssistant("Draft a friendly payment reminder", {invoice: "INV-2041", client: $client, total: total, due: $due}))])
```

### Workshop plan

“Lay out the bookbinding workshop. How many tables and material packs do we need? Give me a floor plan I can correct in the printed order.”

With it: Eight tables seat six people each. We expect 31 people at 14:00. Open tables left to right in two rows of four. Paper comes in packs of ten. Hire is $18 per table and each pack costs $12.

Change guests from 31 to 37 in the PDF and apply. A seventh table opens and hire rises by $18. Use Charts for costs, WidgetKit for capacity or EventKit to draft the start.

@Image(source: "Workshop.png", alt: "The editable PDF beside a six-table seating plan for 31 guests and a $156 order.")

```
$guests = 31
$hour = 14
tables = @Ceil($guests / 6)
packs = @Ceil($guests / 10)
cost = tables * 18 + packs * 12
root = Column([heading, plan, controls, totals, supplies])
heading = Heading("Bookbinding workshop")
layout = [["rect","indigo",24,16,552,34],["text","white",233,39,"Demonstration desk"],["text","muted",26,223,"One dot per guest"],["text","muted",380,223,"Six seats per table"]]
desks = @Each(@Range(0,8), "n", ["rect", n < tables ? "teal" : "gray", 24 + n % 4 * 142, 66 + @Floor(n / 4) * 71, 126, 55])
labels = @Each(@Range(0,8), "n", ["text", "white", 46 + n % 4 * 142, 89 + @Floor(n / 4) * 71, n < tables ? "Table " + (n + 1) + "   ·   " + @Clamp($guests - n * 6, 0, 6) : "Closed"])
seats = @Each(@Range(0, $guests), "i", ["circle", "white", 47 + @Floor(i / 6) % 4 * 142 + i % 6 * 16, 106 + @Floor(i / 24) * 71, 4])
plan = Diagram(tables + " tables open for " + $guests + " people", @Concat(layout, @Concat(desks, @Concat(labels, seats))))
controls = Form([Stepper("Guests", 1, 48, $guests), Stepper("Start hour", 8, 20, $hour)])
totals = Row([Card([Metric("Guests", $guests)]), Card([Metric("Seats left", 48 - $guests)]), Card([Metric("Order total", "$" + cost)])])
supplies = Table(["Supply", "Units", "Cost USD"], [["Tables", tables, tables * 18], ["Paper packs", packs, packs * 12]])
```

### Lease review

“Review this lease before I sign it. Flag anything unusual and tell me what to ask.”

With it: The lease is attached: Flat 4B, 18 Elm Street, Harbour Lettings to Sam Okafor, 12 months from 1 March 2027. Quote the clauses word for word so they can be highlighted in the PDF.

Open PDFKit to see the lease itself with six passages highlighted and a note on each in the margin. Red marks need a change, yellow ones are worth knowing. The AppKit tab lists the same notes.

@Image(source: "Lease.png", alt: "The lease with highlighted clauses and notes in the margin.")

```
root = Column([Heading("Lease review"), Text("Flat 4B, 18 Elm Street · 12 months from 1 March 2027"), summary, deposit, notice, repairs, entry, renewal, water, ask])
summary = Row([Card([Metric("Clauses flagged", 6)]), Card([Metric("Ask to change", 4)])])
deposit = Highlight("keep the deposit to cover professional cleaning at the end of the tenancy, whatever the condition of the flat", "Deductions should match real damage. Ask to remove “whatever the condition”.", "warning")
notice = Highlight("the tenant must give the landlord ninety days written notice", "The landlord gives only thirty days. Ask for the same period both ways.", "warning")
repairs = Highlight("responsible for all repairs under $500, including repairs to heating and plumbing", "Heating and plumbing are usually the landlord’s duty.", "warning")
entry = Highlight("may enter the flat at any time to inspect it", "Ask for 24 hours’ notice except in emergencies.", "warning")
renewal = Highlight("renews automatically for another twelve months", "Note the date you would need to give notice.", "info")
water = Highlight("Water is included in the rent", "One less bill to set up.", "info")
ask = Button("Draft questions for the landlord", @ToAssistant("Draft polite questions about the four clauses to change", {flagged: 6, change: 4}))
```

### Volunteer sign-up

“Make a sign-up sheet for the riverside cleanup with shifts, T-shirt sizes and a signature.”

With it: Shifts: Saturday morning, Saturday afternoon, Sunday morning. Sizes S to XL. Meet at the boathouse; gloves, bags and lunch are provided. Ask about allergies and photo consent.

Pick a shift in PDFKit, apply the changes, then sign in the AppKit pad. The status line confirms the signature. In PDFKit, an unsigned sheet has a real signature field and radio buttons; once signed, the PDF carries your signature as ink.

@Image(source: "Volunteer.png", alt: "Riverside cleanup registration with shift choices, shirt size and a signature line.")

[Download the sign-up PDF](https://ahmedfahim21.github.io/OpenUIApple/signup.pdf)

```
$name = "Alex Morgan"
$shift = "Saturday morning"
$size = "M"
$medical = ""
$photos = false
$signature = []
root = Form([title, intro, name, shift, size, medical, photos, signature, status, submit], "signup")
title = Heading("Riverside cleanup")
intro = Text("Meet at the boathouse. Gloves, bags and lunch provided.")
name = Input("Full name", $name, {required: true, minLength: 2})
shift = Radio("Shift", ["Saturday morning", "Saturday afternoon", "Sunday morning"], $shift)
size = Select("T-shirt size", ["S", "M", "L", "XL"], $size)
medical = TextArea("Allergies or medical notes", $medical)
photos = Checkbox("I agree to appear in event photos", $photos)
signature = Signature("Volunteer signature", $signature)
status = Text(@Count($signature) > 0 ? "Signed by " + $name + " for " + $shift : "Sign above to confirm your place.")
submit = Button("Submit sign-up", @ToAssistant("Submit this volunteer sign-up", {name: $name, shift: $shift}))
```

### Expense report

“Turn my Mumbai client-visit receipts into an expense report I can submit.”

With it: Employee Priya Nair, Project Atlas, trip from 2 December 2026. Receipts: Dec 2 flight Bengaluru to Mumbai ₹6,420; Dec 2 taxi to the client office ₹780; Dec 2 team lunch ₹2,350; Dec 3 hotel, one night ₹8,900; Dec 3 dinner with the client ₹3,100. Meals may be excluded. It stays a draft until my manager approves it.

Turn off Include meals: the reimbursement drops and the meals slice leaves the donut. Every printed page says DRAFT until Manager approved is checked, then an APPROVED stamp replaces it.

@Image(source: "Expense.png", alt: "The Mumbai expense form with receipts and a breakdown by category.")

```
$employee = "Priya Nair"
$from = "2026-12-02"
$meals = true
$receipts = false
$approved = false
expenses = [{date: "Dec 2", item: "Flight Bengaluru to Mumbai", kind: "Travel", amount: 6420}, {date: "Dec 2", item: "Taxi to client office", kind: "Travel", amount: 780}, {date: "Dec 2", item: "Team lunch", kind: "Meals", amount: 2350}, {date: "Dec 3", item: "Hotel, one night", kind: "Lodging", amount: 8900}, {date: "Dec 3", item: "Dinner with client", kind: "Meals", amount: 3100}]
mealCost = @Sum(@Filter(expenses, "kind", "==", "Meals").amount)
claim = @Sum(expenses.amount) - ($meals ? 0 : mealCost)
root = Column([Heading("Expense report"), Text("Client visit · Mumbai · Project Atlas"), approval, draft, who, table, split, totals, checks, submit])
who = Form([Input("Employee", $employee, {required: true}), DatePicker("Trip start", $from), Toggle("Include meals", $meals)])
table = Table(["Date", "Item", "Category", "Amount"], @Each(expenses, "e", [e.date, e.item, e.kind, "₹" + e.amount]))
split = Card([Text("By category"), PieChart(["Travel", "Lodging", "Meals"], [7200, 8900, $meals ? 5450 : 0])])
draft = Watermark($approved ? "" : "Draft")
approval = Stamp($approved ? "Approved" : "", "positive")
totals = Form([Metric("Receipts", "₹" + @Sum(expenses.amount)), Metric("Meals excluded", "₹" + ($meals ? 0 : mealCost)), Metric("To reimburse", "₹" + claim)])
checks = Form([Checkbox("Receipts attached", $receipts), Checkbox("Manager approved", $approved)])
submit = Button("Submit for reimbursement", @ToAssistant("Submit this expense report", {employee: $employee, total: claim, approved: $approved}))
```

### Kyoto trip pack

“Put our Kyoto weekend into a printable pack: the route between sights, a day plan and a checklist.”

With it: Friday to Sunday, two nights at Ryokan Yachiyo. Sights: Kyoto Station (34.9858, 135.7588), Fushimi Inari (34.9671, 135.7727), Kiyomizu-dera (34.9949, 135.785), Gion (35.0037, 135.7752). Friday: Shinkansen from Tokyo, check in, walk through Gion. Saturday: Fushimi Inari at sunrise, tea in Higashiyama, kaiseki dinner. Sunday: Kiyomizu-dera, Nishiki Market, train home. To do: book the Shinkansen, confirm the ryokan, reserve dinner.

Open PDFKit: three pages with bookmarks, a printed Apple Maps image of the driving route on the first, the day plan on the second and a fillable checklist on the third. Map images need internet.

@Image(source: "Kyoto.png", alt: "A PDF itinerary with an Apple Maps snapshot, travel times and checklist.")

```
$train = true
$ryokan = false
$dinner = false
$notes = ""
drive = Query("directions", {stops: [["Kyoto Station", 34.9858, 135.7588], ["Fushimi Inari", 34.9671, 135.7727], ["Kiyomizu-dera", 34.9949, 135.785], ["Gion", 35.0037, 135.7752]], mode: "driving"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
root = Column([Heading("Kyoto weekend"), Text("Friday to Sunday · 2 nights · Ryokan Yachiyo"), Row([Card([Metric("Driving between sights", drive.minutes + " min")]), Card([Metric("Distance", drive.km + " km")])]), Route(drive.stops, drive.path), legs, PageBreak(), Heading("Day by day"), days, PageBreak(), Heading("Before you go"), checks, Progress(($train ? 34 : 0) + ($ryokan ? 33 : 0) + ($dinner ? 33 : 0)), notes])
legs = Table(["From", "To", "Minutes"], @Each(drive.legs, "l", [l.from, l.to, l.minutes]))
days = Table(["Day", "Morning", "Afternoon", "Evening"], [["Friday", "Shinkansen from Tokyo", "Check in at the ryokan", "Walk through Gion"], ["Saturday", "Fushimi Inari at sunrise", "Tea in Higashiyama", "Kaiseki dinner"], ["Sunday", "Kiyomizu-dera", "Nishiki Market", "Train home"]])
checks = Form([Checkbox("Book the Shinkansen", $train), Checkbox("Confirm the ryokan", $ryokan), Checkbox("Reserve the kaiseki dinner", $dinner)])
notes = TextArea("Notes for the group", $notes)
```

### Bike return

“The rider paid a $75 deposit. What do I refund if the helmet is missing?”

With it: Riverside Cycles, bike B-204. Replacement costs: lock and key $30, lights $15, helmet $20. The lock and lights came back; the helmet didn't.

Mark the helmet returned in PDFKit and apply the changes. The refund rises from $55 to $75. Save the corrected receipt with Command-S.

@Image(source: "Bike.png", alt: "An unchecked helmet deducts $20 from a $75 deposit. The receipt shows a $55 refund.")

```
$lock = true
$light = true
$helmet = false
lockFee = $lock ? 0 : 30
lightFee = $light ? 0 : 15
helmetFee = $helmet ? 0 : 20
fees = lockFee + lightFee + helmetFee
root = Column([Heading("Bike return"), Text("Riverside Cycles · B-204 · $75 deposit"), checks, lines, Metric("Deductions", "$" + fees), Metric("Refund due", "$" + (75 - fees)), Text(fees > 0 ? "Confirm missing equipment before issuing the refund." : "All equipment returned.")])
checks = Form([Checkbox("Lock and key returned", $lock), Checkbox("Lights returned", $light), Checkbox("Helmet returned", $helmet)])
lines = Table(["Equipment", "Replacement (USD)", "Deduct (USD)"], [["Lock and key", 30, lockFee], ["Lights", 15, lightFee], ["Helmet", 20, helmetFee]])
```

### Catering order

“Plan lunch for 36 people including 8 vegetarian meals. Can we fit the order in $450?”

With it: Standard meals are $12 and vegetarian meals $10. Pickup at 12:30 from the south hall. The contact is the events team.

In PDFKit, change Standard meals from 28 to 31 and choose Apply Changes. The total rises from $416 to $452, putting lunch $2 over budget.

@Image(source: "Catering.png", alt: "The fillable lunch order and AppKit controls show the same quantities and remaining budget.")

```
$standard = 28
$veg = 8
total = $standard * 12 + $veg * 10
root = Column([Heading("Team lunch"), Text("South hall · 12:30 pickup"), Form([Stepper("Standard meals", 0, 60, $standard), Stepper("Vegetarian meals", 0, 60, $veg)]), Table(["Menu", "Count", "Price (USD)", "Total (USD)"], [["Standard", $standard, 12, $standard * 12], ["Vegetarian", $veg, 10, $veg * 10]]), Metric("Lunches", $standard + $veg), Metric("Total", "$" + total), Text(total <= 450 ? "$" + (450 - total) + " remaining" : "$" + (total - 450) + " over budget"), Input("Contact", $contact)])
$contact = "Events team"
```

## MapKit

### Walking tour

“Walk me from the Louvre to Notre-Dame by way of Pont Neuf. How long will it take?”

With it: Show the route on a map with the time and distance of each leg.

The model names the places and Apple Maps finds them, then plans a real walking route along the Seine. Minutes and distance come from the same directions. Needs internet.

@Image(source: "ParisWalk.png", alt: "The route along the Seine from the Louvre to Notre-Dame via Pont Neuf.")

```
walk = Query("directions", {stops: ["Louvre Museum", "Pont Neuf", "Notre-Dame de Paris"], near: "Paris", mode: "walking"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
root = Card([Heading("Seine walk"), Row([Metric("Walking time", walk.minutes + " min"), Metric("Distance", walk.km + " km")]), Route(walk.stops, walk.path), Table(["From", "To", "Minutes"], @Each(walk.legs, "l", [l.from, l.to, l.minutes]))])
```

### Delivery run

“Plan today’s four Berlin deliveries for van 2 with drive times, and let the driver tick them off.”

With it: Van 2 leaves Depot Kreuzberg (52.4986, 13.403) at 9:00. Stops in order: Café Rosa (52.507, 13.4249), 3 parcels; Bookshop Mitte (52.5265, 13.4011), 1 parcel; Clinic Prenzlauer Berg (52.5395, 13.4246), 6 parcels; Bakery Wedding (52.5502, 13.3591), 2 parcels. The driver should be able to message the next customer.

Driving directions give each leg its own time. Tick Café Rosa and Bookshop Mitte: progress and parcels left update, and the next customer in the message moves on. Needs internet.

@Image(source: "Delivery.png", alt: "Berlin delivery stops connected by driving directions.")

```
$hour = 9
$rosa = false
$books = false
$clinic = false
$bakery = false
run = Query("directions", {stops: [["Depot Kreuzberg", 52.4986, 13.403], ["Café Rosa", 52.507, 13.4249], ["Bookshop Mitte", 52.5265, 13.4011], ["Clinic Prenzlauer Berg", 52.5395, 13.4246], ["Bakery Wedding", 52.5502, 13.3591]], mode: "driving"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
done = ($rosa ? 1 : 0) + ($books ? 1 : 0) + ($clinic ? 1 : 0) + ($bakery ? 1 : 0)
next = !$rosa ? "Café Rosa" : (!$books ? "Bookshop Mitte" : (!$clinic ? "Clinic Prenzlauer Berg" : (!$bakery ? "Bakery Wedding" : "nobody")))
root = Column([Heading("Today’s deliveries"), Text("Van 2  ·  leaves the Kreuzberg depot at 9:00"), Row([Card([Metric("Driving", run.minutes + " min")]), Card([Metric("Stops done", done + " of 4"), Metric("Next stop", next)]), Card([Progress(done * 25)])]), Route(run.stops, run.path), eta, stops, notify])
eta = Table(["Next stop", "Drive", "km"], @Each(run.legs, "l", [l.to, l.minutes + " min", l.km]))
stops = Form([Checkbox("Café Rosa  ·  3 parcels", $rosa), Checkbox("Bookshop Mitte  ·  1 parcel", $books), Checkbox("Clinic Prenzlauer Berg  ·  6 parcels", $clinic), Checkbox("Bakery Wedding  ·  2 parcels", $bakery)])
notify = Button("Message the next customer", @ToAssistant("Tell " + next + " the van is on its way", {stop: next, done: done}))
```

### Pharmacy nearby

“I’m at Hotel Le Marais in Paris and need a pharmacy within walking distance.”

With it: The hotel is at 48.8575, 2.3601. Let me choose a walking radius of 500 m, 1 km or 2 km.

Apple Maps searches around the hotel and lists pharmacies nearest first. Switch the radius to 2 km: the shaded circle grows and the search runs again. Needs internet.

@Image(source: "Pharmacy.png", alt: "Pins for nearby pharmacies around the Paris hotel.")

```
$radius = "1 km"
meters = $radius == "500 m" ? 500 : ($radius == "1 km" ? 1000 : 2000)
spots = Query("nearby", {query: "pharmacy", near: ["Hotel Le Marais", 48.8575, 2.3601], meters: meters}, {pins: [], rows: [], count: 0})
root = Column([Heading("Pharmacy nearby"), Text("Around Hotel Le Marais, Paris"), Form([Segmented("Walking radius", ["500 m", "1 km", "2 km"], $radius), Metric("Found", spots.count)]), Map(spots.pins), Area("Walking radius", 48.8575, 2.3601, meters), Table(["Pharmacy", "Distance"], spots.rows)])
```

### Apartment shortlist

“Compare the three Amsterdam flats I saved: rent, size, the walk to Centraal and what the street looks like.”

With it: Canal flat (52.3738, 4.883): $1,950, 58 m². Park studio (52.358, 4.8686): $1,480, 38 m². Harbour loft (52.3842, 4.9026): $2,200, 72 m². Centraal station is at 52.3791, 4.9003. I want to ask the agent for a viewing.

Choose Park studio. Look Around shows its street, the walk to Centraal is recalculated and the rent drops to $1,480. Ask for a viewing to see the event the host receives. Needs internet.

@Image(source: "Apartments.png", alt: "The shortlisted Amsterdam apartments and their location relative to Centraal.")

```
$pick = "Canal flat"
lat = $pick == "Canal flat" ? 52.3738 : ($pick == "Park studio" ? 52.358 : 52.3842)
lon = $pick == "Canal flat" ? 4.883 : ($pick == "Park studio" ? 4.8686 : 4.9026)
rent = $pick == "Canal flat" ? 1950 : ($pick == "Park studio" ? 1480 : 2200)
commute = Query("directions", {stops: [[$pick, lat, lon], ["Amsterdam Centraal", 52.3791, 4.9003]], mode: "walking"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
root = Column([Heading("Apartment shortlist"), Form([Segmented("Flat", ["Canal flat", "Park studio", "Harbour loft"], $pick)]), Row([Card([Metric("Rent", "$" + rent)]), Card([Metric("Walk to Centraal", commute.minutes + " min")])]), LookAround($pick, lat, lon), Route(commute.stops, commute.path), compare, viewing])
compare = Table(["Flat", "Rent", "Size"], [["Canal flat", "$1,950", "58 m²"], ["Park studio", "$1,480", "38 m²"], ["Harbour loft", "$2,200", "72 m²"]])
viewing = Button("Ask the agent for a viewing", @ToAssistant("Request a viewing for the " + $pick, {flat: $pick, rent: rent}))
```
