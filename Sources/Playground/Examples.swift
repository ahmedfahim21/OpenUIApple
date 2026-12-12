struct Example: Codable {
    let title: String
    let source: String

    static let all = [
        Example(title: "Trip checklist", source: """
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
        Example(title: "Registration form", source: """
        $name = "Kai"
        $day = "Friday"
        $guest = false
        root = Form([title, name, day, guest, summary, reset])
        title = Heading("Studio visit")
        name = Input("Your name", $name)
        day = Select("Visit day", ["Friday", "Saturday"], $day)
        guest = Checkbox("Bring a guest", $guest)
        summary = Text($name + "  ·  " + $day)
        reset = Button("Start over", @Reset($name, $day, $guest))
        """),
        Example(title: "Monthly budget", source: """
        root = Card([title, chart, table])
        title = Heading("December spending")
        chart = BarChart(["Rent", "Food", "Transit"], [920, 380, 125])
        table = Table(["Category", "Budget", "Spent"], [["Rent", "$920", "$920"], ["Food", "$400", "$380"], ["Transit", "$150", "$125"]])
        """),
        Example(title: "Walking tour", source: """
        root = Card([title, places, stops])
        title = Heading("Along the Seine")
        places = Map([["Louvre", 48.8606, 2.3376], ["Pont Neuf", 48.857, 2.341], ["Notre-Dame", 48.853, 2.3499]])
        stops = List(["Start at the Louvre", "Cross Pont Neuf", "Finish at Notre-Dame"])
        """),
        Example(title: "Study card", source: """
        $show = false
        root = Card([question, hint, reveal])
        question = Heading("What is a stable sort?")
        hint = Text($show ? "Equal elements keep their original order." : "Think about equal elements.")
        reveal = Button($show ? "Hide answer" : "Reveal answer", @Set($show, !$show))
        """)
    ]
}
