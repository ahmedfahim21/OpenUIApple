struct Example: Codable {
    let title: String
    let request: String
    let source: String

    static let all = [
        Example(title: "Studio metrics",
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
        Example(title: "Travel budget",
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
        nights = Metric("Nights in " + $city, $days)
        options = Card([city, rate, Divider(), Row([days, rail])])
        city = Segmented("City", ["Kyoto", "Osaka", "Nara"], $city)
        rate = Slider("Nightly rate · USD", 50, 300, $rate)
        days = Stepper("Nights", 1, 14, $days)
        rail = Toggle("Rail pass · $85", $rail)
        cost = BarChart(["Stay", "Rail"], [$days * $rate, $rail ? 85 : 0])
        reset = Button("Restore defaults", @Reset($days, $rate, $rail, $city))
        """),
        Example(title: "Trip checklist",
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
        Example(title: "Registration form",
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
        Example(title: "Monthly budget",
                request: "Compare my December spending with the budget. How much is left for food?",
                source: """
        root = Card([title, chart, table])
        title = Heading("December spending")
        chart = BarChart(["Rent", "Food", "Transit"], [920, 380, 125])
        table = Table(["Category", "Budget", "Spent"], [["Rent", "$920", "$920"], ["Food", "$400", "$380"], ["Transit", "$150", "$125"]])
        """),
        Example(title: "Walking tour",
                request: "Show me the Louvre, Pont Neuf and Notre-Dame in that order along the Seine.",
                source: """
        root = Card([title, places, stops])
        title = Heading("Seine stops · direct connections")
        places = Route([["Louvre", 48.8606, 2.3376], ["Pont Neuf", 48.857, 2.341], ["Notre-Dame", 48.853, 2.3499]])
        stops = List(["Start at the Louvre", "Cross Pont Neuf", "Finish at Notre-Dame"])
        """),
        Example(title: "Study card",
                request: "Quiz me on stable sorting. Give me a hint before revealing the answer.",
                source: """
        $show = false
        root = Card([question, hint, reveal])
        question = Heading("What is a stable sort?")
        hint = Text($show ? "Equal elements keep their original order." : "Think about equal elements.")
        reveal = Button($show ? "Hide answer" : "Reveal answer", @Set($show, !$show))
        """),
        Example(title: "Print quote",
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
        """)
    ]
}
