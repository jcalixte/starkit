import scripts/monitor
import starkit.{Bottom, Left, Notify, Right, Seat, Top}

pub fn each_side_is_seated_on_the_side_it_names_test() {
  assert monitor.seats("left") == [Seat(Left)]
  assert monitor.seats("top") == [Seat(Top)]
  assert monitor.seats("right") == [Seat(Right)]
  assert monitor.seats("bottom") == [Seat(Bottom)]
}

pub fn a_side_is_read_however_it_was_typed_test() {
  assert monitor.seats("  LEFT  ") == [Seat(Left)]
  assert monitor.seats("l") == [Seat(Left)]
  assert monitor.seats("above") == [Seat(Top)]
  assert monitor.seats("below") == [Seat(Bottom)]
}

pub fn nothing_typed_moves_no_screen_test() {
  assert monitor.seats("")
    == [Notify("monitor takes a side: left, top, right or bottom.")]
}

pub fn a_word_that_is_not_a_side_moves_no_screen_test() {
  assert monitor.seats("laft")
    == [Notify("\"laft\" is not a side. Try left, top, right or bottom.")]
}
