enum Destination: String, Codable, CaseIterable {
    case app = "AppKit"
    case pdf = "PDFKit"
    case map = "MapKit"
    case widget = "WidgetKit"
    case activity = "ActivityKit"
    case event = "EventKit"
    case chart = "Charts"
    case preview = "Quick Look"

    /// AppKit renders every answer, maps and documents included. PDFKit and MapKit list the answers made for them.
    var samples: [Int] {
        Example.all.indices.filter { index in
            let example = Example.all[index]
            switch self {
            case .app: return true
            case .pdf, .map: return example.destination == self
            case .preview: return example.destination == .pdf
            case .event: return example.source.contains("$hour =")
            case .chart: return ["Venue capacity", "Catering order", "Bike return", "Kyoto trip pack", "Walking tour", "Delivery run"].contains(example.title)
            case .activity: return ["Delivery run", "Venue capacity", "Catering order", "Coffee stock"].contains(example.title)
            case .widget: return example.source.contains("Metric(")
            }
        }
    }

    var section: String {
        switch self {
        case .app: return "Every answer"
        case .widget: return "Widget snapshots"
        case .activity: return "Live status"
        case .event: return "Calendar drafts"
        case .chart: return "Chart a table"
        case .preview: return "Preview files"
        case .pdf: return "Documents to send"
        case .map: return "Places and routes"
        }
    }
}

/// A request, the facts that come with it, and the OpenUI Lang a model returned for it. The DocC examples article is generated from this list.
struct Example: Codable {
    let destination: Destination
    let icon: String
    let title: String
    let request: String
    /// The facts the person gives with the request. Live mode sends them to the model, which has no other way to know them.
    let data: String
    /// What to try first, shown in the playground and in the docs.
    let hint: String
    let source: String
    /// OpenUI Lang for a document the answer reviews, printed to a PDF the PDFKit tab annotates.
    var attachment: String? = nil

    /// What Live mode sends: the request, its facts, and the text of any attached document.
    var message: String {
        var parts = [request, data]
        if let attachment {
            // The quoted text of each component, in order, is the document a person would paste.
            let quoted = try! Regex(#""((?:[^"\\]|\\.)*)""#)
            parts.append(attachment.matches(of: quoted).compactMap { $0.output[1].substring.map(String.init) }.joined(separator: "\n"))
        }
        return parts.joined(separator: "\n\n")
    }

    static let all = [
        Example(destination: .app, icon: "waveform", title: "Studio metrics",
                request: "Compare this week’s podcast plays with the last 30 days. Which episodes lead?",
                data: "Last 7 days: 12,480 listeners, 648 hours listened, 4,286 downloads. Daily plays 25, 38, 29, 52, 43, 69, 74. Top episodes: Design notes 428 plays, After hours 314, Field recordings 163. Last 30 days: 48,612 listeners, 2,892 hours, 17,640 downloads. Plays every few days 10, 27, 21, 38, 32, 49, 45, 32, 61, 57, 77, 83. Top episodes: Design notes 1,850, After hours 1,286, Field recordings 914. My listening goal is 80% of last month.",
                hint: "Change the reporting period to update all three metrics, the sparkline and the episode rankings. Drag the slider to test the gauge.",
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
                data: "Staying at a ryokan in Kyoto. Osaka and Nara are options too. Rates run from about $50 to $300 a night. The rail pass is optional.",
                hint: "The renderer turns the assumptions into controls. Increase Nights from four to five and the total moves from $565 to $685. Turn off the rail pass and it drops to $600. The bars and total use the same bindings, so neither edit needs another model call.",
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
        Example(destination: .app, icon: "chart.xyaxis.line", title: "Spending trend",
                request: "Am I over budget this year? Show where the money went and what trimming groceries would save.",
                data: "Monthly budget $3,000. Spending Jan to Jun: $2,840, $3,120, $2,950, $3,410, $3,060, $3,380. Housing is $1,500 every month. Groceries: 620, 700, 650, 810, 690, 760. Travel: 180, 300, 160, 420, 220, 380. Everything else: 540, 620, 640, 680, 650, 740.",
                hint: "Compare the two lines: spending crossed the $3,000 budget in February, April, May and June. Drag Trim groceries to 20% and the saving by December updates. The stacked areas and the donut use the same months.",
                source: """
        $trim = 10
        spent = 18760
        budget = 18000
        root = Column([Heading("Spending this year"), Text("Household budget, January to June."), totals, Card([Text("Monthly spending against budget"), trend]), Card([Text("By category"), mix]), Row([Card([Text("Where it went"), share]), Card([plan])])])
        totals = Row([Card([Metric("Spent", "$" + spent)]), Card([Metric("Budget", "$" + budget)]), Card([Metric(spent > budget ? "Over budget" : "Left", "$" + (spent > budget ? spent - budget : budget - spent))])])
        trend = LineChart(["Jan", "Feb", "Mar", "Apr", "May", "Jun"], {Spent: [2840, 3120, 2950, 3410, 3060, 3380], Budget: [3000, 3000, 3000, 3000, 3000, 3000]})
        mix = AreaChart(["Jan", "Feb", "Mar", "Apr", "May", "Jun"], {Housing: [1500, 1500, 1500, 1500, 1500, 1500], Groceries: [620, 700, 650, 810, 690, 760], Travel: [180, 300, 160, 420, 220, 380], Other: [540, 620, 640, 680, 650, 740]})
        share = PieChart(["Housing", "Groceries", "Travel", "Other"], [9000, 4230, 1660, 3870])
        plan = Form([Slider("Trim groceries by %", 0, 30, $trim), Metric("Saved by December", "$" + @Round(4230 * $trim / 100, 0))])
        """),
        Example(destination: .app, icon: "house", title: "Bill split",
                request: "Split December’s rent and bills between Maya, Leo and Sam. Maya has the bigger room.",
                data: "Rent $2,400, electricity $140, internet $60. Maya pays a $300 premium for the bigger room; the rest is shared equally. Help me draft a message explaining the split to my flatmates.",
                hint: "Raise the room premium to $400. Maya’s slice of the donut grows while Leo and Sam pay less. Choose Draft a message to review the amounts before asking your model for a reply.",
                source: """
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
        """),
        Example(destination: .app, icon: "creditcard", title: "Subscription audit",
                request: "Can I get my subscriptions under $50 a month? Let me try cuts and compare the yearly savings.",
                data: "Music $10.99, video $15.49, cloud storage $2.99 and gym $39 monthly. I already cancelled news. Let me adjust the budget and copy only the new cancellations.",
                hint: "Turn off Gym. The remaining services cost $29.47 a month and save $468 a year. Try a different cap or ask for another combination that keeps the gym.",
                source: """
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
        """),
        Example(destination: .app, icon: "globe", title: "Meeting planner",
                request: "Find a time for a one-hour call with teammates in London, Berlin and New York.",
                data: "Working hours are 9:00 to 17:00 local time. Berlin is one hour ahead of London and New York five hours behind. I want to send a calendar invite once we pick a time.",
                hint: "At 15:00 in London everyone is working. Step to 16:00 and Berlin reaches 17:00, outside working hours, so the verdict changes. Draft the invite to see the times the host receives.",
                source: """
        $hour = 15
        root = Column([Heading("Find a meeting time"), Text("Working hours are 9:00 to 17:00 in every city."), pick, cities, verdict, invite])
        pick = Form([Stepper("Start · London time", 0, 23, $hour)])
        berlin = ($hour + 1) % 24
        newYork = ($hour + 19) % 24
        cities = Row([Card([Metric("London", $hour + ":00"), Badge($hour >= 9 && $hour < 17 ? "WORKING" : "OUTSIDE HOURS")]), Card([Metric("Berlin", berlin + ":00"), Badge(berlin >= 9 && berlin < 17 ? "WORKING" : "OUTSIDE HOURS")]), Card([Metric("New York", newYork + ":00"), Badge(newYork >= 9 && newYork < 17 ? "WORKING" : "OUTSIDE HOURS")])])
        works = $hour >= 9 && $hour < 17 && berlin >= 9 && berlin < 17 && newYork >= 9 && newYork < 17
        verdict = TextContent(works ? "Everyone is inside working hours." : "Someone is outside working hours. Try another start time.", "large")
        invite = Button("Draft the calendar invite", @ToAssistant("Draft a one-hour invite at " + $hour + ":00 London time", {london: $hour, berlin: berlin, newYork: newYork}))
        """),
        Example(destination: .app, icon: "printer", title: "Print quote",
                request: "Quote four photo prints. Let me change the quantity before I save the estimate.",
                data: "Your app prices prints through the price query and saves estimates with the saveQuote mutation, both taking the number of copies.",
                hint: "Change four prints to six. The registered price handler supplies the new $7.50 total. Save quote is a separate action that stores the estimate in memory. The host owns the price calculation and no order is placed.",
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
        Example(destination: .app, icon: "person.3", title: "Venue capacity",
                request: "We have 120 seats and 96 confirmed guests. How many walk-ins can we admit?",
                data: "Rooftop screening at 19:00. Crew of 4 also take seats. Walk-ins can range from 0 to 16; crew from 0 to 8.",
                hint: "Change the walk-in count. In Use answer, preview a widget with remaining seats and attendance.",
                source: """
        $hour = 19
        $extra = 8
        $crew = 4
        used = 96 + $extra + $crew
        free = 120 - used
        root = Column([Heading("Rooftop screenings"), Text("19:00 · 120 seats · 96 confirmed guests"), Row([Card([Metric("Seats left", free)]), Card([Metric("Attendance", used)])]), Card([Gauge("Capacity", @Round(used * 100 / 120, 0)), Stepper("Walk-ins", 0, 16, $extra), Stepper("Crew", 0, 8, $crew)]), Table(["Group", "Seats"], [["Confirmed", 96], ["Walk-ins", $extra], ["Crew", $crew]])])
        """),
        Example(destination: .app, icon: "shippingbox", title: "Coffee stock",
                request: "We sell 64 cups a day at 18 grams per cup. How much coffee should I order for the weekend?",
                data: "Coffee comes in 1 kg bags and there's no stock on hand. The weekend is 3 trading days. Each cup also needs a cup and a lid.",
                hint: "Adjust demand or the number of trading days. Save the supply table as CSV for Numbers or export the daily demand as a widget.",
                source: """
        $cups = 64
        $days = 3
        beans = $cups * 18 * $days
        bags = (beans + 999 - ((beans + 999) % 1000)) / 1000
        root = Column([Heading("Weekend coffee order"), Text("18 g per cup · 1 kg bags · no stock on hand"), Row([Card([Metric("Bags to order", bags)]), Card([Metric("Coffee needed", beans + " g")])]), Card([Slider("Cups per day", 20, 160, $cups), Stepper("Trading days", 1, 7, $days)]), Table(["Supply", "Quantity", "Unit"], [["Coffee", bags, "kg bags"], ["Cups", $cups * $days, "each"], ["Lids", $cups * $days, "each"]])])
        """),
        Example(destination: .pdf, icon: "doc.text", title: "Freelance invoice",
                request: "Invoice Northwind for the website refresh: a $900 workshop, 12 design hours at $95 and a year of hosting. Add VAT.",
                data: "From Lumen Studio, 12 Harbour Road, Bristol, invoice INV-2041. Bill Northwind Traders, due 15 January 2027. Hosting is $240 a year. VAT is 20%. Mark it paid when the payment arrives, and let me copy a one-line summary.",
                hint: "In PDFKit, enter 16 design hours and choose Apply Changes to update the subtotal and VAT. Turn on Payment received and a PAID stamp lands on the invoice. In PDFKit it prints with a ruled table, a totals block and the stamp.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "text.magnifyingglass", title: "Lease review",
                request: "Review this lease before I sign it. Flag anything unusual and tell me what to ask.",
                data: "The lease is attached: Flat 4B, 18 Elm Street, Harbour Lettings to Sam Okafor, 12 months from 1 March 2027. Quote the clauses word for word so they can be highlighted in the PDF.",
                hint: "Open PDFKit to see the lease itself with six passages highlighted and a note on each in the margin. Red marks need a change, yellow ones are worth knowing. The AppKit tab lists the same notes.",
                source: """
        root = Column([Heading("Lease review"), Text("Flat 4B, 18 Elm Street · 12 months from 1 March 2027"), summary, deposit, notice, repairs, entry, renewal, water, ask])
        summary = Row([Card([Metric("Clauses flagged", 6)]), Card([Metric("Ask to change", 4)])])
        deposit = Highlight("keep the deposit to cover professional cleaning at the end of the tenancy, whatever the condition of the flat", "Deductions should match real damage. Ask to remove “whatever the condition”.", "warning")
        notice = Highlight("the tenant must give the landlord ninety days written notice", "The landlord gives only thirty days. Ask for the same period both ways.", "warning")
        repairs = Highlight("responsible for all repairs under $500, including repairs to heating and plumbing", "Heating and plumbing are usually the landlord’s duty.", "warning")
        entry = Highlight("may enter the flat at any time to inspect it", "Ask for 24 hours’ notice except in emergencies.", "warning")
        renewal = Highlight("renews automatically for another twelve months", "Note the date you would need to give notice.", "info")
        water = Highlight("Water is included in the rent", "One less bill to set up.", "info")
        ask = Button("Draft questions for the landlord", @ToAssistant("Draft polite questions about the four clauses to change", {flagged: 6, change: 4}))
        """,
                attachment: """
        root = Card([title, parties, term, deposit, notice, repairs, pets, entry, renewal, utilities])
        title = Heading("Residential tenancy agreement")
        parties = Text("Flat 4B, 18 Elm Street. Between Harbour Lettings, the landlord, and Sam Okafor, the tenant.")
        term = Text("1. Term and rent. This agreement begins on 1 March 2027 and runs for twelve months. Rent of $1,850 is due on the first day of each month. A late fee of $75 applies to rent received after the third day of the month.")
        deposit = Text("2. Deposit. The tenant pays a security deposit equal to two months' rent. The landlord may keep the deposit to cover professional cleaning at the end of the tenancy, whatever the condition of the flat.")
        notice = Text("3. Ending the agreement. To end this agreement, the tenant must give the landlord ninety days written notice. The landlord may end the agreement with thirty days notice.")
        repairs = Text("4. Repairs. The tenant is responsible for all repairs under $500, including repairs to heating and plumbing.")
        pets = Text("5. Pets. No pets are allowed without the landlord's prior written consent.")
        entry = Text("6. Access. The landlord may enter the flat at any time to inspect it.")
        renewal = Text("7. Renewal. This agreement renews automatically for another twelve months unless either party gives notice.")
        utilities = Text("8. Utilities. The tenant pays electricity, gas and internet. Water is included in the rent.")
        """),
        Example(destination: .pdf, icon: "signature", title: "Volunteer sign-up",
                request: "Make a sign-up sheet for the riverside cleanup with shifts, T-shirt sizes and a signature.",
                data: "Shifts: Saturday morning, Saturday afternoon, Sunday morning. Sizes S to XL. Meet at the boathouse; gloves, bags and lunch are provided. Ask about allergies and photo consent.",
                hint: "Pick a shift in PDFKit, apply the changes, then sign in the AppKit pad. The status line confirms the signature. In PDFKit, an unsigned sheet has a real signature field and radio buttons; once signed, the PDF carries your signature as ink.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "receipt", title: "Expense report",
                request: "Turn my Mumbai client-visit receipts into an expense report I can submit.",
                data: "Employee Priya Nair, Project Atlas, trip from 2 December 2026. Receipts: Dec 2 flight Bengaluru to Mumbai ₹6,420; Dec 2 taxi to the client office ₹780; Dec 2 team lunch ₹2,350; Dec 3 hotel, one night ₹8,900; Dec 3 dinner with the client ₹3,100. Meals may be excluded. It stays a draft until my manager approves it.",
                hint: "Turn off Include meals: the reimbursement drops and the meals slice leaves the donut. Every printed page says DRAFT until Manager approved is checked, then an APPROVED stamp replaces it.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "book.pages", title: "Kyoto trip pack",
                request: "Put our Kyoto weekend into a printable pack: the route between sights, a day plan and a checklist.",
                data: "Friday to Sunday, two nights at Ryokan Yachiyo. Sights: Kyoto Station (34.9858, 135.7588), Fushimi Inari (34.9671, 135.7727), Kiyomizu-dera (34.9949, 135.785), Gion (35.0037, 135.7752). Friday: Shinkansen from Tokyo, check in, walk through Gion. Saturday: Fushimi Inari at sunrise, tea in Higashiyama, kaiseki dinner. Sunday: Kiyomizu-dera, Nishiki Market, train home. To do: book the Shinkansen, confirm the ryokan, reserve dinner.",
                hint: "Open PDFKit: three pages with bookmarks, a printed Apple Maps image of the driving route on the first, the day plan on the second and a fillable checklist on the third. Map images need internet.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "bicycle", title: "Bike return",
                request: "The rider paid a $75 deposit. What do I refund if the helmet is missing?",
                data: "Riverside Cycles, bike B-204. Replacement costs: lock and key $30, lights $15, helmet $20. The lock and lights came back; the helmet didn't.",
                hint: "Mark the helmet returned in PDFKit and apply the changes. The refund rises from $55 to $75. Save the corrected receipt with Command-S.",
                source: """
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
        """),
        Example(destination: .pdf, icon: "fork.knife", title: "Catering order",
                request: "Plan lunch for 36 people including 8 vegetarian meals. Can we fit the order in $450?",
                data: "Standard meals are $12 and vegetarian meals $10. Pickup at 12:30 from the south hall. The contact is the events team.",
                hint: "In PDFKit, change Standard meals from 28 to 31 and choose Apply Changes. The total rises from $416 to $452, putting lunch $2 over budget.",
                source: """
        $standard = 28
        $veg = 8
        total = $standard * 12 + $veg * 10
        root = Column([Heading("Team lunch"), Text("South hall · 12:30 pickup"), Form([Stepper("Standard meals", 0, 60, $standard), Stepper("Vegetarian meals", 0, 60, $veg)]), Table(["Menu", "Count", "Price (USD)", "Total (USD)"], [["Standard", $standard, 12, $standard * 12], ["Vegetarian", $veg, 10, $veg * 10]]), Metric("Lunches", $standard + $veg), Metric("Total", "$" + total), Text(total <= 450 ? "$" + (450 - total) + " remaining" : "$" + (total - 450) + " over budget"), Input("Contact", $contact)])
        $contact = "Events team"
        """),
        Example(destination: .map, icon: "figure.walk", title: "Walking tour",
                request: "Walk me from the Louvre to Notre-Dame by way of Pont Neuf. How long will it take?",
                data: "Show the route on a map with the time and distance of each leg.",
                hint: "The model names the places and Apple Maps finds them, then plans a real walking route along the Seine. Minutes and distance come from the same directions. Needs internet.",
                source: """
        walk = Query("directions", {stops: ["Louvre Museum", "Pont Neuf", "Notre-Dame de Paris"], near: "Paris", mode: "walking"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
        root = Card([Heading("Seine walk"), Row([Metric("Walking time", walk.minutes + " min"), Metric("Distance", walk.km + " km")]), Route(walk.stops, walk.path), Table(["From", "To", "Minutes"], @Each(walk.legs, "l", [l.from, l.to, l.minutes]))])
        """),
        Example(destination: .map, icon: "shippingbox", title: "Delivery run",
                request: "Plan today’s four Berlin deliveries for van 2 with drive times, and let the driver tick them off.",
                data: "Van 2 leaves Depot Kreuzberg (52.4986, 13.403) at 9:00. Stops in order: Café Rosa (52.507, 13.4249), 3 parcels; Bookshop Mitte (52.5265, 13.4011), 1 parcel; Clinic Prenzlauer Berg (52.5395, 13.4246), 6 parcels; Bakery Wedding (52.5502, 13.3591), 2 parcels. The driver should be able to message the next customer.",
                hint: "Driving directions give each leg its own time. Tick Café Rosa and Bookshop Mitte: progress and parcels left update, and the next customer in the message moves on. Needs internet.",
                source: """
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
        """),
        Example(destination: .map, icon: "cross.case", title: "Pharmacy nearby",
                request: "I’m at Hotel Le Marais in Paris and need a pharmacy within walking distance.",
                data: "The hotel is at 48.8575, 2.3601. Let me choose a walking radius of 500 m, 1 km or 2 km.",
                hint: "Apple Maps searches around the hotel and lists pharmacies nearest first. Switch the radius to 2 km: the shaded circle grows and the search runs again. Needs internet.",
                source: """
        $radius = "1 km"
        meters = $radius == "500 m" ? 500 : ($radius == "1 km" ? 1000 : 2000)
        spots = Query("nearby", {query: "pharmacy", near: ["Hotel Le Marais", 48.8575, 2.3601], meters: meters}, {pins: [], rows: [], count: 0})
        root = Column([Heading("Pharmacy nearby"), Text("Around Hotel Le Marais, Paris"), Form([Segmented("Walking radius", ["500 m", "1 km", "2 km"], $radius), Metric("Found", spots.count)]), Map(spots.pins), Area("Walking radius", 48.8575, 2.3601, meters), Table(["Pharmacy", "Distance"], spots.rows)])
        """),
        Example(destination: .map, icon: "building.2", title: "Apartment shortlist",
                request: "Compare the three Amsterdam flats I saved: rent, size, the walk to Centraal and what the street looks like.",
                data: "Canal flat (52.3738, 4.883): $1,950, 58 m². Park studio (52.358, 4.8686): $1,480, 38 m². Harbour loft (52.3842, 4.9026): $2,200, 72 m². Centraal station is at 52.3791, 4.9003. I want to ask the agent for a viewing.",
                hint: "Choose Park studio. Look Around shows its street, the walk to Centraal is recalculated and the rent drops to $1,480. Ask for a viewing to see the event the host receives. Needs internet.",
                source: """
        $pick = "Canal flat"
        lat = $pick == "Canal flat" ? 52.3738 : ($pick == "Park studio" ? 52.358 : 52.3842)
        lon = $pick == "Canal flat" ? 4.883 : ($pick == "Park studio" ? 4.8686 : 4.9026)
        rent = $pick == "Canal flat" ? 1950 : ($pick == "Park studio" ? 1480 : 2200)
        commute = Query("directions", {stops: [[$pick, lat, lon], ["Amsterdam Centraal", 52.3791, 4.9003]], mode: "walking"}, {minutes: 0, km: 0, stops: [], path: [], legs: []})
        root = Column([Heading("Apartment shortlist"), Form([Segmented("Flat", ["Canal flat", "Park studio", "Harbour loft"], $pick)]), Row([Card([Metric("Rent", "$" + rent)]), Card([Metric("Walk to Centraal", commute.minutes + " min")])]), LookAround($pick, lat, lon), Route(commute.stops, commute.path), compare, viewing])
        compare = Table(["Flat", "Rent", "Size"], [["Canal flat", "$1,950", "58 m²"], ["Park studio", "$1,480", "38 m²"], ["Harbour loft", "$2,200", "72 m²"]])
        viewing = Button("Ask the agent for a viewing", @ToAssistant("Request a viewing for the " + $pick, {flat: $pick, rent: rent}))
        """)
    ]
}
