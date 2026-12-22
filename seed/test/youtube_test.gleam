import gleam/option.{None, Some}
import scripts/youtube

pub fn watch_url_test() {
  assert youtube.video_id("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn short_url_test() {
  assert youtube.video_id("https://youtu.be/dQw4w9WgXcQ") == Ok("dQw4w9WgXcQ")
}

pub fn shorts_url_test() {
  assert youtube.video_id("https://www.youtube.com/shorts/dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn embed_url_test() {
  assert youtube.video_id("https://www.youtube.com/embed/dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn live_url_test() {
  assert youtube.video_id("https://www.youtube.com/live/dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn old_embed_url_test() {
  assert youtube.video_id("https://www.youtube.com/v/dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn bare_id_test() {
  assert youtube.video_id("dQw4w9WgXcQ") == Ok("dQw4w9WgXcQ")
}

pub fn timestamp_is_not_part_of_the_id_test() {
  assert youtube.video_id("https://youtu.be/dQw4w9WgXcQ?t=42")
    == Ok("dQw4w9WgXcQ")
}

pub fn share_tracking_is_not_part_of_the_id_test() {
  assert youtube.video_id("https://youtu.be/dQw4w9WgXcQ?si=aBcDeFgHiJkLmNoP")
    == Ok("dQw4w9WgXcQ")
}

pub fn fragment_is_not_part_of_the_id_test() {
  assert youtube.video_id("https://www.youtube.com/watch?v=dQw4w9WgXcQ#t=1m")
    == Ok("dQw4w9WgXcQ")
}

pub fn mobile_host_test() {
  assert youtube.video_id("https://m.youtube.com/watch?v=dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn no_scheme_test() {
  assert youtube.video_id("youtube.com/watch?v=dQw4w9WgXcQ")
    == Ok("dQw4w9WgXcQ")
}

pub fn surrounding_whitespace_test() {
  assert youtube.video_id("  https://youtu.be/dQw4w9WgXcQ\n")
    == Ok("dQw4w9WgXcQ")
}

pub fn a_parameter_ending_in_v_is_not_the_id_test() {
  assert youtube.video_id(
      "https://www.youtube.com/watch?sv=nonsense&v=dQw4w9WgXcQ",
    )
    == Ok("dQw4w9WgXcQ")
}

pub fn v_after_other_parameters_test() {
  assert youtube.video_id(
      "https://www.youtube.com/watch?app=desktop&v=dQw4w9WgXcQ&feature=share",
    )
    == Ok("dQw4w9WgXcQ")
}

pub fn empty_input_test() {
  assert youtube.video_id("") == Error(Nil)
}

pub fn not_youtube_test() {
  assert youtube.video_id("https://vimeo.com/123456789") == Error(Nil)
}

pub fn a_youtube_page_that_is_not_a_video_test() {
  assert youtube.video_id("https://www.youtube.com/feed/subscriptions")
    == Error(Nil)
}

pub fn too_short_to_be_an_id_test() {
  assert youtube.video_id("dQw4w9WgX") == Error(Nil)
}

pub fn too_long_to_be_an_id_test() {
  assert youtube.video_id("dQw4w9WgXcQtoolong") == Error(Nil)
}

pub fn eleven_characters_is_not_enough_test() {
  assert youtube.video_id("hello world") == Error(Nil)
}

pub fn markdown_is_an_embed_then_a_titled_line_test() {
  assert youtube.markdown(
      "Never Gonna Give You Up",
      "Rick Astley",
      "dQw4w9WgXcQ",
      None,
    )
    == "@[youtube](dQw4w9WgXcQ)\n\n- Never Gonna Give You Up | Rick Astley"
}

pub fn a_title_keeps_its_own_brackets_test() {
  assert youtube.markdown(
      "[Official Video] Never",
      "Rick Astley",
      "abc_-123XYZ",
      None,
    )
    == "@[youtube](abc_-123XYZ)\n\n- [Official Video] Never | Rick Astley"
}

/// The asymmetry is deliberate: it is what the Script Kit lib did.
pub fn the_title_is_normalised_and_the_channel_is_not_test() {
  assert youtube.markdown(
      "Don\u{2019}t Stop",
      "Bob\u{2019}s Channel",
      "dQw4w9WgXcQ",
      None,
    )
    == "@[youtube](dQw4w9WgXcQ)\n\n- Don't Stop | Bob\u{2019}s Channel"
}

pub fn a_shared_moment_starts_the_embed_test() {
  assert youtube.markdown(
      "Never Gonna Give You Up",
      "Rick Astley",
      "dQw4w9WgXcQ",
      Some(1591),
    )
    == "@[youtube](dQw4w9WgXcQ?start=1591)\n\n- Never Gonna Give You Up | Rick Astley"
}

pub fn start_time_from_a_share_link_test() {
  assert youtube.start_time(
      "https://youtu.be/F2SQSV_ZRJI?si=hc3BU97s2Im12Ng7&t=1591",
    )
    == Some(1591)
}

pub fn start_time_in_units_test() {
  assert youtube.start_time(
      "https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=1h2m3s",
    )
    == Some(3723)
}

pub fn start_time_with_a_trailing_s_test() {
  assert youtube.start_time("https://youtu.be/dQw4w9WgXcQ?t=42s") == Some(42)
}

pub fn start_time_in_the_fragment_test() {
  assert youtube.start_time("https://www.youtube.com/watch?v=dQw4w9WgXcQ#t=1m")
    == Some(60)
}

pub fn start_time_of_an_embed_test() {
  assert youtube.start_time(
      "https://www.youtube.com/embed/dQw4w9WgXcQ?start=90",
    )
    == Some(90)
}

pub fn no_start_time_test() {
  assert youtube.start_time("https://youtu.be/dQw4w9WgXcQ") == None
  assert youtube.start_time("dQw4w9WgXcQ") == None
}

pub fn a_zero_or_unreadable_start_time_is_none_test() {
  assert youtube.start_time("https://youtu.be/dQw4w9WgXcQ?t=0") == None
  assert youtube.start_time("https://youtu.be/dQw4w9WgXcQ?t=soon") == None
  assert youtube.start_time("https://youtu.be/dQw4w9WgXcQ?t=-5") == None
}
