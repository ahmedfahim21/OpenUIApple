const examples = [
  {
    "source" : "$tickets = true\n$hotel = false\n$bag = false\nroot = Card([title, date, tickets, hotel, bag, progress, clear])\ntitle = Heading(\"A weekend in Kyoto\")\ndate = Text(\"Friday – Sunday   ·   2 nights\")\ntickets = Checkbox(\"Book the train\", $tickets)\nhotel = Checkbox(\"Confirm the ryokan\", $hotel)\nbag = Checkbox(\"Pack a day bag\", $bag)\nprogress = Progress(($tickets ? 34 : 0) + ($hotel ? 33 : 0) + ($bag ? 33 : 0))\nclear = Button(\"Restore defaults\", @Reset($tickets, $hotel, $bag))",
    "title" : "Trip checklist"
  },
  {
    "source" : "$name = \"Kai\"\n$day = \"Friday\"\n$guest = false\nroot = Form([title, name, day, guest, summary, reset])\ntitle = Heading(\"Studio visit\")\nname = Input(\"Your name\", $name)\nday = Select(\"Visit day\", [\"Friday\", \"Saturday\"], $day)\nguest = Checkbox(\"Bring a guest\", $guest)\nsummary = Text($name + \"  ·  \" + $day)\nreset = Button(\"Start over\", @Reset($name, $day, $guest))",
    "title" : "Registration form"
  },
  {
    "source" : "root = Card([title, chart, table])\ntitle = Heading(\"December spending\")\nchart = BarChart([\"Rent\", \"Food\", \"Transit\"], [920, 380, 125])\ntable = Table([\"Category\", \"Budget\", \"Spent\"], [[\"Rent\", \"$920\", \"$920\"], [\"Food\", \"$400\", \"$380\"], [\"Transit\", \"$150\", \"$125\"]])",
    "title" : "Monthly budget"
  },
  {
    "source" : "root = Card([title, places, stops])\ntitle = Heading(\"Along the Seine\")\nplaces = Map([[\"Louvre\", 48.8606, 2.3376], [\"Pont Neuf\", 48.857, 2.341], [\"Notre-Dame\", 48.853, 2.3499]])\nstops = List([\"Start at the Louvre\", \"Cross Pont Neuf\", \"Finish at Notre-Dame\"])",
    "title" : "Walking tour"
  },
  {
    "source" : "$show = false\nroot = Card([question, hint, reveal])\nquestion = Heading(\"What is a stable sort?\")\nhint = Text($show ? \"Equal elements keep their original order.\" : \"Think about equal elements.\")\nreveal = Button($show ? \"Hide answer\" : \"Reveal answer\", @Set($show, !$show))",
    "title" : "Study card"
  }
]
