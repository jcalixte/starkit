//// Shelf-owned: vendored into ~/.starkit and overwritten on every install. Every Script importing
//// this module shares its fate.

import gleam/string

/// Must stay character-for-character the Script Kit lib's mapping, including an em dash becoming
/// two hyphens: that is what the existing notes contain.
pub fn normalise(text: String) -> String {
  text
  |> string.replace("\u{2018}", "'")
  |> string.replace("\u{2019}", "'")
  |> string.replace("\u{201C}", "\"")
  |> string.replace("\u{201D}", "\"")
  |> string.replace("\u{2013}", "-")
  |> string.replace("\u{2014}", "--")
  |> string.replace("\u{2026}", "...")
}
