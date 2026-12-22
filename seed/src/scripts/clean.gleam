//// Kills every running application except the ones in `keep`. Kill never asks, so a name missing
//// from `keep` is an application closed with whatever was unsaved in it.

import gleam/list
import gleam/string
import starkit.{type Effect, type Script, Decides, Kill, RunningApps, Script}

pub fn script() -> Script {
  Script(
    keyword: "clean",
    name: "Clean",
    other_keywords: [],
    needs: [RunningApps],
    asks: Decides,
    run: fn(_input, context) { kills(context.running_apps, keep) },
  )
}

/// The applications to leave running. Write the name macOS shows on this machine, in full and in
/// its language: `Google Chrome`, not `Chrome`. Case and surrounding spaces do not matter.
///
/// Force-terminating Finder only makes macOS start it again.
const keep = ["Finder"]

/// Never Killed, whatever `keep` says: a Kill aimed at Starkit would end the run partway down its
/// own list.
const untouchable = ["Starkit"]

pub fn kills(running_apps: List(String), keep: List(String)) -> List(Effect) {
  running_apps
  |> list.filter(fn(app) { !is_spared(app, keep) })
  |> list.map(Kill)
}

fn is_spared(app: String, keep: List(String)) -> Bool {
  list.append(untouchable, keep)
  |> list.any(same_application(_, app))
}

/// Whole names only: prefix or substring matching would make a keep list unpredictable.
fn same_application(one: String, other: String) -> Bool {
  normalise(one) == normalise(other)
}

fn normalise(name: String) -> String {
  name |> string.trim |> string.lowercase
}
