//// Must stay in sync with `EffectTests.everyKind` in the Swift half: the string below is character
//// for character the reply it decodes, and nothing generates either half from the other.

import entry
import gleam/string
import starkit.{
  Bottom, Browse, Copy, Kill, Left, Notify, Open, Paste, Right, Seat, Top,
}

pub fn every_effect_crosses_the_wire_under_its_own_field_name_test() {
  assert entry.encode([
      Open("Slack"),
      Browse("https://gleam.run"),
      Kill("Notion"),
      Copy("kept"),
      Paste("hello"),
      Seat(Left),
      Notify("nothing to do"),
    ])
    == "{\"effects\":[{\"kind\":\"open\",\"app\":\"Slack\"},{\"kind\":\"browse\",\"url\":\"https://gleam.run\"},{\"kind\":\"kill\",\"app\":\"Notion\"},{\"kind\":\"copy\",\"text\":\"kept\"},{\"kind\":\"paste\",\"text\":\"hello\"},{\"kind\":\"seat\",\"side\":\"left\"},{\"kind\":\"notify\",\"message\":\"nothing to do\"}]}"
}

pub fn every_side_crosses_the_wire_as_its_own_word_test() {
  assert entry.encode([Seat(Left), Seat(Top), Seat(Right), Seat(Bottom)])
    == "{\"effects\":[{\"kind\":\"seat\",\"side\":\"left\"},{\"kind\":\"seat\",\"side\":\"top\"},{\"kind\":\"seat\",\"side\":\"right\"},{\"kind\":\"seat\",\"side\":\"bottom\"}]}"
}

pub fn deciding_on_nothing_is_an_empty_list_and_not_a_refusal_test() {
  assert entry.encode([]) == "{\"effects\":[]}"
}

pub fn text_that_would_break_the_json_is_escaped_test() {
  assert entry.encode([Notify("she said \"go\"\nthen left")])
    == "{\"effects\":[{\"kind\":\"notify\",\"message\":\"she said \\\"go\\\"\\nthen left\"}]}"
}

/// Compared by field name instead of whole, so adding a Script to the seed does not fail this but
/// renaming a field does.
pub fn a_manifest_carries_the_field_names_the_shelf_reads_test() {
  let manifests = entry.describe()

  assert string.contains(manifests, "\"keyword\":\"youtube\"")
  assert string.contains(manifests, "\"other_keywords\":[\"yt\"]")
  assert string.contains(manifests, "\"needs\":[\"running_apps\"]")
  assert string.contains(manifests, "\"asks\":null")
}
