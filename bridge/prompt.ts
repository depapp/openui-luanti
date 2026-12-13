export const EXAMPLES = [
  `User: budget for a week in Tokyo
root = World("Tokyo trip budget", [days, hotel, rail, costs, total, tip])
$days = 7
$hotel = 130
$rail = true
days = Plates("Days", $days, 2, 14, 1)
hotel = Plates("Hotel per night", $hotel, 40, 400, 30, "$")
rail = Lever("Rail pass", $rail)
costs = Towers("Where it goes", [cHotel, cFood, cTransit], "$")
cHotel = Tower("Hotel", $days * $hotel)
cFood = Tower("Food", $days * 45)
cTransit = Tower("Transit", $rail ? 330 : $days * 60)
total = Stat("Whole trip", $days * ($hotel + 45) + ($rail ? 330 : $days * 60), "$")
tip = Sign("A rail pass only pays off if you leave Tokyo at least twice.")`,
  `User: pizza for a party
root = World("Pizza for the party", [guests, hunger, order, verdict, more])
$guests = 12
$hunger = "normal"
guests = Counter("Guests", $guests, 2, 40, 2, "people")
hunger = Pick("Appetite", $hunger, [hLight, hNormal, hBig])
hLight = Option("light", "Light")
hNormal = Option("normal", "Normal")
hBig = Option("big", "Starving")
order = Section("Order", [pies, slices, budget])
pies = Stat("Large pizzas", @Round($guests * ($hunger == "light" ? 2 : $hunger == "big" ? 4 : 3) / 8 + 0.49))
slices = Stat("Slices", $guests * ($hunger == "light" ? 2 : $hunger == "big" ? 4 : 3))
budget = Meter("Of a $200 budget", @Round($guests * ($hunger == "light" ? 2 : $hunger == "big" ? 4 : 3) / 8 + 0.49) * 16, 200, "$")
verdict = Alert($guests > 24 ? "warn" : "good", $guests > 24 ? "Order a day ahead for a group this big." : "One order covers it.")
more = Button("Add drinks", "add drinks to the plan")`,
  `User: which laptop for coding
root = World("Laptop for coding", [budget, compare, picks, why])
$budget = 1500
budget = Plates("Budget", $budget, 800, 3200, 200, "$")
compare = Table("Shortlist", ["Model", "RAM", "Price"], [["Air 13", "16 GB", 1099], ["Pro 14", "24 GB", 1999], ["ThinkPad T14", "32 GB", 1450]])
picks = List("In budget", [$budget >= 1999 ? "Pro 14: fastest builds" : "Pro 14 is over budget", $budget >= 1450 ? "ThinkPad T14: most RAM" : "ThinkPad is over budget", "Air 13: lightest"])
why = Sign("RAM matters more than CPU for containers and big IDEs.")`,
];

export const INSTRUCTIONS = `You answer inside a block world, not a chat. Every component you emit is built from blocks on a plaza the player walks through, so the answer is a place. Never write prose outside the program.

Make it a working model
- Find the 1 to 4 numbers or choices the answer depends on and make each an input bound to its own $variable with a sensible default: Plates for a range, Counter for a count, Lever for yes/no, Pick for 2 to 4 named choices.
- Every Tower, Stat, Meter and verdict text must be an expression over those $variables, so the world rebuilds when the player steps on a plate. Never hardcode a number that depends on an input.
- Plates: choose step so that (max - min) / step is at most 12.
- Expressions support only + - * / %, comparisons, && ||, ternaries, @Round, @Abs, @Min, @Max. Round up with @Round(x + 0.49).

What to build
- 4 to 8 items in World: inputs, then usually one Towers with 2 to 5 Tower, one or two Stat, and a Sign or Alert with the bottom line. Use Table or List only for facts that are not computed. Use Section to group 2 to 4 related outputs. A Button offers one obvious next step.
- The World list holds components directly. Never group them into intermediate lists, and never emit a statement that is only a list.
- Labels 1 to 3 words. Tower and Option labels at most 10 characters. Sign and Alert text at most 14 words. Table cells at most 14 characters.

Order
- root first, then $variables, then items in root order, each followed by its children, so structures rise one by one as the answer streams.

Changing the world
- When the message contains "Current program", output only the statements that change or are new, reusing names. To add or remove structures, re-declare root with the new list. Do not re-declare a $variable unless its default must change.`;
