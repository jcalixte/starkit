//// The Vocabulary: the whole interface between a Script and the Shelf. A Script returns Effects,
//// and only the Shelf touches the machine.
////
//// Vendored into ~/.starkit and overwritten on every install. Do not edit it there; edit
//// seed/src/starkit.gleam in the Starkit repo.

import gleam/javascript/promise.{type Promise}

pub type Effect {
  /// Bring an application to the front, launching it if it is not running.
  Open(app: String)

  /// Open a URL with whatever registered its scheme. The url must be a full one, scheme and all.
  Browse(url: String)

  /// Terminate an application without asking it first: no prompt, no save dialog.
  Kill(app: String)

  /// Put text on the clipboard. Needs no Accessibility grant.
  Copy(text: String)

  /// Put text on the clipboard, give focus back to whatever was frontmost before the Shelf
  /// appeared, and synthesise the paste keystroke. The text stays on the clipboard afterwards.
  Paste(text: String)

  /// Put the screen that is not the main one on a side of the one that is, with their centres
  /// aligned. Refused unless exactly one screen is attached beside the main one.
  Seat(side: Side)

  /// Show a message in the bar. The only way a Script reports anything, including failure.
  Notify(message: String)
}

/// Which side of the main screen a Seat puts the other one on.
pub type Side {
  Left
  Top
  Right
  Bottom
}

/// A slice of machine state the Shelf gathers for a Script that declares it. Scripts cannot read
/// the machine themselves.
pub type Need {
  /// The names of the applications currently running.
  RunningApps
}

/// Fields for undeclared Needs hold their empty value.
pub type Context {
  Context(running_apps: List(String))
}

/// Whether a Script asks for a line of Input before it decides. A Script that Asks gets an Input
/// stage in the bar, Seeded from the clipboard.
pub type Asking {
  /// `run` still receives an Input: empty unless one was typed after the Keyword.
  Decides

  /// The label is what the empty field shows.
  Asks(for: String)
}

/// `run` receives the Input typed after the Keyword and returns the Effects to perform. Write
/// `Script` unless you reach the network: there is no synchronous HTTP on this target.
pub type Script {
  Script(
    keyword: String,
    name: String,
    /// Further Keywords this Script answers to, like `["yt"]` for `youtube`. `keyword` is the module
    /// name; these may be anything. An exact match on any Keyword beats a prefix match.
    other_keywords: List(String),
    needs: List(Need),
    asks: Asking,
    run: fn(String, Context) -> List(Effect),
  )

  /// A Script that reaches the network. Under the same 5 s deadline as any other.
  Fetching(
    keyword: String,
    name: String,
    other_keywords: List(String),
    needs: List(Need),
    asks: Asking,
    run: fn(String, Context) -> Promise(List(Effect)),
  )
}

pub fn empty_context() -> Context {
  Context(running_apps: [])
}
