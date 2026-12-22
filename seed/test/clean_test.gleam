import scripts/clean
import starkit.{Context, Kill, RunningApps, Script}

const nothing_kept: List(String) = []

pub fn everything_running_is_killed_test() {
  assert clean.kills(["Safari", "Slack", "Zed"], nothing_kept)
    == [Kill("Safari"), Kill("Slack"), Kill("Zed")]
}

pub fn nothing_running_is_nothing_to_kill_test() {
  assert clean.kills([], nothing_kept) == []
}

pub fn the_order_the_shelf_gathered_them_in_is_kept_test() {
  assert clean.kills(["Zed", "Safari"], nothing_kept)
    == [Kill("Zed"), Kill("Safari")]
}

pub fn a_kept_application_is_not_killed_test() {
  assert clean.kills(["Safari", "Slack"], ["Slack"]) == [Kill("Safari")]
}

pub fn keeping_everything_that_runs_kills_nothing_test() {
  assert clean.kills(["Safari", "Slack"], ["Slack", "Safari"]) == []
}

pub fn a_kept_application_that_is_not_running_changes_nothing_test() {
  assert clean.kills(["Safari"], ["Photoshop"]) == [Kill("Safari")]
}

pub fn the_keep_list_is_not_case_sensitive_test() {
  assert clean.kills(["Safari"], ["safari"]) == []
}

pub fn a_kept_name_written_with_stray_spaces_still_keeps_test() {
  assert clean.kills(["Safari"], [" Safari "]) == []
}

pub fn a_longer_name_is_a_different_application_test() {
  assert clean.kills(["Safari Technology Preview"], ["Safari"])
    == [Kill("Safari Technology Preview")]
}

pub fn starkit_is_never_killed_test() {
  assert clean.kills(["Starkit"], nothing_kept) == []
}

pub fn starkit_survives_a_screen_full_of_applications_test() {
  assert clean.kills(["Safari", "Starkit", "Slack"], nothing_kept)
    == [Kill("Safari"), Kill("Slack")]
}

pub fn starkit_is_never_killed_however_it_is_spelled_test() {
  assert clean.kills(["starkit"], nothing_kept) == []
}

pub fn the_script_declares_the_running_apps_it_filters_test() {
  let assert Script(needs:, ..) = clean.script()
  assert needs == [RunningApps]
}

pub fn the_script_kills_what_the_shelf_handed_it_test() {
  let assert Script(run:, ..) = clean.script()
  assert run("", Context(running_apps: ["Safari", "Starkit"]))
    == [Kill("Safari")]
}

pub fn anything_typed_after_the_keyword_is_ignored_test() {
  let assert Script(run:, ..) = clean.script()
  assert run("everything", Context(running_apps: ["Safari"]))
    == [Kill("Safari")]
}

pub fn the_shipped_keep_list_spares_finder_test() {
  let assert Script(run:, ..) = clean.script()
  assert run("", Context(running_apps: ["Finder", "Safari"]))
    == [Kill("Safari")]
}
