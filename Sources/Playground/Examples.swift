enum Destination: String, Codable, CaseIterable {
    case app = "AppKit"
    case pdf = "PDFKit"
    case map = "MapKit"

    // Editable documents can also be reviewed in AppKit after Apply Changes.
    var samples: [Int] {
        Example.all.indices.filter {
            let category = Example.all[$0].destination
            return category == self || (self == .app && category == .pdf)
        }
    }

    var section: String {
        switch self {
        case .app: return "Interactive examples"
        case .pdf: return "Fillable documents"
        case .map: return "Maps and routes"
        }
    }
}

struct Example: Codable {
    let destination: Destination
    let icon: String
    let title: String
    let request: String
    let source: String

    static let all = [
        Example(destination: .app, icon: "waveform", title: "Studio metrics",
                request: "Compare this week’s podcast plays with the last 30 days. Which episodes lead?",
                source: """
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
        """),
        Example(destination: .app, icon: "airplane", title: "Travel budget",
                request: "Four nights in Kyoto at $120 a night, plus an $85 rail pass. What if we stay longer?",
                source: """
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
        """),
        Example(destination: .app, icon: "chart.bar", title: "Monthly budget",
                request: "Compare my December spending with the budget. How much is left for food?",
                source: """
        root = Card([title, chart, table])
        title = Heading("December spending")
        chart = BarChart(["Rent", "Food", "Transit"], [920, 380, 125])
        table = Table(["Category", "Budget", "Spent"], [["Rent", "$920", "$920"], ["Food", "$400", "$380"], ["Transit", "$150", "$125"]])
        """),
        Example(destination: .app, icon: "rectangle.on.rectangle", title: "Study card",
                request: "Quiz me on stable sorting. Give me a hint before revealing the answer.",
                source: """
        $show = false
        root = Card([question, hint, reveal])
        question = Heading("What is a stable sort?")
        hint = Text($show ? "Equal elements keep their original order." : "Think about equal elements.")
        reveal = Button($show ? "Hide answer" : "Reveal answer", @Set($show, !$show))
        """),
        Example(destination: .app, icon: "bolt", title: "Print quote",
                request: "Quote four photo prints. Let me change the quantity before I save the estimate.",
                source: """
        $copies = 4
        quote = Query("price", {copies: $copies}, "Calculating…")
        save = Mutation("saveQuote", {copies: $copies})
        root = Column([title, Row([Card([count]), Card([total])]), submit, status])
        title = Heading("Photo prints")
        count = Stepper("Copies", 1, 20, $copies)
        total = Metric("Estimated cost", quote)
        submit = Button("Save quote", @Run(save))
        status = Text(save.status == "success" ? save.data : "Saved quotes stay in this session.")
        """),
        Example(destination: .app, icon: "shippingbox", title: "Order planner",
                request: "How many cartons do I need for a shipment of twelve bottles per carton?",
                source: """
        $cartons = 3
        $express = false
        root = Column([Heading("Plan a shipment"), totals, choices, chart, reset])
        totals = Row([Card([Stepper("Cartons", 1, 24, $cartons)]), Card([Metric("Bottles", $cartons * 12)]), Card([Metric("Shipping · USD", $cartons * 8 + ($express ? 15 : 0))])])
        choices = Card([Toggle("Express delivery · $15", $express)])
        chart = Card([Text("Shipping breakdown · USD"), BarChart(["Freight", "Express"], [$cartons * 8, $express ? 15 : 0])])
        reset = Button("Restore defaults", @Reset($cartons, $express))
        """),
        Example(destination: .app, icon: "clock", title: "Focus planner",
                request: "Help me split a two-hour study session into focus time and a break.",
                source: """
        $minutes = 90
        root = Column([Heading("Two hours to study"), times, controls, chart])
        times = Row([Card([Metric("Focus · min", $minutes)]), Card([Metric("Break · min", 120 - $minutes)])])
        controls = Card([Slider("Focus minutes", 30, 120, $minutes), Buttons([Button("One hour", @Set($minutes, 60)), Button("Reset", @Reset($minutes))])])
        chart = Card([Gauge("Time spent focused", $minutes * 100 / 120)])
        """),
        Example(destination: .pdf, icon: "person.text.rectangle", title: "Registration form",
                request: "Make a studio visit form for Friday or Saturday. Let each visitor bring a guest.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "checklist", title: "Trip checklist",
                request: "I booked the train for a weekend in Kyoto. Help me track the hotel and packing.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "person.crop.rectangle", title: "Visitor pass",
                request: "Prepare a visitor pass with a host, arrival window and badge return checklist.",
                source: """
        $visitor = "Anika Rao"
        $host = "Design team"
        $slot = "Morning"
        $issued = false
        $returned = false
        root = Form([Heading("Visitor pass"), Text("Reception copy"), guest, host, slot, Heading("Badge log"), issued, returned])
        guest = Input("Visitor", $visitor, {required: true})
        host = Input("Host", $host, {required: true})
        slot = Select("Arrival", ["Morning", "Afternoon", "Evening"], $slot)
        issued = Checkbox("Badge issued", $issued)
        returned = Checkbox("Badge returned", $returned)
        """),
        Example(destination: .pdf, icon: "camera", title: "Gear checkout",
                request: "Make an equipment checkout sheet for a shoot, with an accessory checklist and return notes.",
                source: """
        $kit = "Camera A"
        $owner = "Studio crew"
        $battery = true
        $card = false
        $notes = ""
        root = Form([Heading("Equipment checkout"), kit, owner, Heading("Accessories"), battery, card, notes])
        kit = Select("Kit", ["Camera A", "Camera B", "Audio recorder"], $kit)
        owner = Input("Checked out to", $owner, {required: true})
        battery = Checkbox("Spare battery", $battery)
        card = Checkbox("Memory card", $card)
        notes = Input("Condition on return", $notes)
        """),
        Example(destination: .pdf, icon: "text.bubble", title: "Event feedback",
                request: "Collect a rating, a useful takeaway and a suggestion after a workshop.",
                source: """
        $rating = "Good"
        $learned = ""
        $next = ""
        $share = false
        root = Form([Heading("Workshop feedback"), rating, learned, next, share])
        rating = Select("How was the workshop?", ["Excellent", "Good", "Needs work"], $rating)
        learned = Input("What will you use first?", $learned)
        next = Input("What should we cover next?", $next)
        share = Checkbox("Share my feedback anonymously", $share)
        """),
        Example(destination: .map, icon: "map", title: "Walking tour",
                request: "Show me the Louvre, Pont Neuf and Notre-Dame in that order along the Seine.",
                source: """
        root = Card([title, places, stops])
        title = Heading("Seine stops · direct connections")
        places = Route([["Louvre", 48.8606, 2.3376], ["Pont Neuf", 48.857, 2.341], ["Notre-Dame", 48.853, 2.3499]])
        stops = List(["Start at the Louvre", "Cross Pont Neuf", "Finish at Notre-Dame"])
        """),
        Example(destination: .map, icon: "building.columns", title: "Bengaluru sights",
                request: "Show me three places to visit around central Bengaluru.",
                source: """
        root = Map([["Cubbon Park", 12.9763, 77.5929], ["Vidhana Soudha", 12.9797, 77.5907], ["Lalbagh", 12.9507, 77.5848]])
        """),
        Example(destination: .map, icon: "tram", title: "Tokyo rail stops",
                request: "Show Tokyo, Kyoto and Osaka in travel order. Connect the stops for an overview.",
                source: """
        root = Route([["Tokyo Station", 35.6812, 139.7671], ["Kyoto Station", 34.9858, 135.7588], ["Shin-Osaka", 34.7335, 135.5002]])
        """),
        Example(destination: .map, icon: "leaf", title: "London parks",
                request: "Compare four London parks and see how far apart they are.",
                source: """
        root = Map([["Hyde Park", 51.5073, -0.1657], ["Regent’s Park", 51.5313, -0.1569], ["Green Park", 51.5067, -0.1428], ["St James’s Park", 51.5025, -0.1348]])
        """)
    ]
}
