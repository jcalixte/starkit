//// Puts the second screen where it physically stands. macOS remembers an arrangement per set of
//// screens, so run it once per desk.

import gleam/string
import starkit.{
  type Effect, type Script, Bottom, Decides, Left, Notify, Right, Script, Seat,
  Top,
}

pub fn script() -> Script {
  Script(
    keyword: "monitor",
    name: "Monitor arrangement",
    other_keywords: ["mon"],
    needs: [],
    asks: Decides,
    run: fn(input, _context) { seats(input) },
  )
}

pub fn seats(input: String) -> List(Effect) {
  case input |> string.trim |> string.lowercase {
    "left" | "l" -> [Seat(Left)]
    "top" | "t" | "above" -> [Seat(Top)]
    "right" | "r" -> [Seat(Right)]
    "bottom" | "b" | "below" -> [Seat(Bottom)]
    "" -> [Notify("monitor takes a side: left, top, right or bottom.")]
    typed -> [
      Notify(
        "\"" <> typed <> "\" is not a side. Try left, top, right or bottom.",
      ),
    ]
  }
}
