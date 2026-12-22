//// Opens everything you need for a working day.
////
//// A stub: fill in the app list on your own machine.

import starkit.{type Script, Decides, Script}

pub fn script() -> Script {
  Script(
    keyword: "work",
    name: "Work",
    other_keywords: [],
    needs: [],
    asks: Decides,
    run: fn(_input, _context) {
      // One starkit.Open per application, in the order you want them opened — the last one ends up
      // frontmost. For example:
      //
      //   [starkit.Open("Ghostty"), starkit.Open("Slack")]
      []
    },
  )
}
