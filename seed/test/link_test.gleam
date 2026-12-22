//// Only the pure half is tested. The last section pins pages `link` gets wrong, as they behave and
//// not as they should.

import scripts/link

pub fn a_plain_h1_test() {
  assert link.title_in("<html><body><h1>Getting Started</h1></body></html>")
    == Ok("Getting Started")
}

pub fn attributes_are_not_the_title_test() {
  assert link.title_in("<h1 class=\"title\" id=\"top\">Getting Started</h1>")
    == Ok("Getting Started")
}

pub fn a_closing_tag_with_a_space_in_it_test() {
  assert link.title_in("<h1>Getting Started</h1 >") == Ok("Getting Started")
}

pub fn tags_inside_the_title_are_dropped_and_their_text_kept_test() {
  assert link.title_in("<h1><span class=\"a\">Getting</span> Started</h1>")
    == Ok("Getting Started")
}

pub fn whitespace_is_collapsed_the_way_a_browser_collapses_it_test() {
  assert link.title_in("<h1>\n    Getting\n    Started\n  </h1>")
    == Ok("Getting Started")
}

pub fn a_non_breaking_space_is_a_space_test() {
  assert link.title_in("<h1>Getting\u{00A0}Started</h1>")
    == Ok("Getting Started")
}

pub fn an_escaped_ampersand_is_an_ampersand_test() {
  assert link.title_in("<h1>Design &amp; Build</h1>") == Ok("Design & Build")
}

pub fn escaped_quotes_and_apostrophes_come_back_test() {
  assert link.title_in("<h1>&quot;Don&#39;t Stop&quot;</h1>")
    == Ok("\"Don't Stop\"")
}

pub fn an_escaped_entity_is_not_decoded_twice_test() {
  assert link.title_in("<h1>Write &amp;lt; in HTML</h1>")
    == Ok("Write &lt; in HTML")
}

pub fn escaped_angle_brackets_come_back_test() {
  assert link.title_in("<h1>Reading &lt;h1&gt; tags</h1>")
    == Ok("Reading <h1> tags")
}

pub fn a_page_with_no_h1_test() {
  assert link.title_in("<html><head><title>Only a title</title></head></html>")
    == Error(Nil)
}

pub fn an_empty_h1_test() {
  assert link.title_in("<h1></h1>") == Error(Nil)
}

pub fn an_h1_holding_only_an_image_test() {
  assert link.title_in("<h1><img src=\"logo.svg\" alt=\"Acme\"></h1>")
    == Error(Nil)
}

pub fn an_h1_that_is_never_closed_test() {
  assert link.title_in("<h1>Getting Started") == Error(Nil)
}

pub fn a_longer_tag_name_that_starts_the_same_way_test() {
  assert link.title_in("<h1group data-x=\"y\">Nope</h1group><h1>Real</h1>")
    == Ok("Real")
}

pub fn an_empty_page_test() {
  assert link.title_in("") == Error(Nil)
}

// The pages it gets wrong. These assert the wrong answer on purpose: if one starts failing, the
// scan has been changed and the change should be deliberate.

pub fn the_first_h1_wins_even_when_the_second_is_the_title_test() {
  assert link.title_in(
      "<header><h1>Acme Blog</h1></header><h1>Getting Started</h1>",
    )
    == Ok("Acme Blog")
}

pub fn a_commented_out_h1_is_read_as_the_title_test() {
  assert link.title_in("<!-- <h1>Old draft</h1> --><h1>Getting Started</h1>")
    == Ok("Old draft")
}

pub fn an_h1_inside_a_script_is_read_as_the_title_test() {
  assert link.title_in(
      "<script>var tpl = \"<h1>{{title}}</h1>\";</script><h1>Getting Started</h1>",
    )
    == Ok("{{title}}")
}

pub fn an_uppercase_h1_is_not_found_test() {
  assert link.title_in("<H1>Getting Started</H1>") == Error(Nil)
}

pub fn an_entity_outside_the_table_survives_raw_test() {
  assert link.title_in("<h1>Design &mdash; Build</h1>")
    == Ok("Design &mdash; Build")
}

pub fn a_greater_than_inside_an_attribute_ends_the_tag_early_test() {
  assert link.title_in("<h1 data-path=\"a>b\">Getting Started</h1>")
    == Ok("b\">Getting Started")
}

pub fn an_https_url_is_fetchable_test() {
  assert link.fetchable("https://example.com/start")
    == Ok("https://example.com/start")
}

pub fn an_uppercase_scheme_is_still_https_test() {
  assert link.fetchable("HTTPS://Example.com/Start")
    == Ok("HTTPS://Example.com/Start")
}

pub fn surrounding_whitespace_is_not_the_url_test() {
  assert link.fetchable("  https://example.com\n") == Ok("https://example.com")
}

pub fn http_is_refused_and_told_why_test() {
  assert link.fetchable("http://example.com")
    == Error("Starkit reads https links only, and that one is http.")
}

/// `file://` and `data:` would have this Script read something local and paste it.
pub fn another_scheme_is_refused_by_name_test() {
  assert link.fetchable("ftp://example.com/file.txt")
    == Error("Starkit reads https links only, and that one is ftp.")
}

pub fn a_file_url_is_refused_test() {
  assert link.fetchable("file:///Users/someone/notes.html")
    == Error("Starkit reads https links only, and that one is file.")
}

pub fn a_bare_host_is_refused_test() {
  assert link.fetchable("example.com/start")
    == Error("That does not start with https://: \"example.com/start\"")
}

pub fn a_scheme_with_nothing_after_it_is_refused_test() {
  assert link.fetchable("https://")
    == Error("That does not start with https://: \"https://\"")
}

pub fn a_sentence_containing_a_separator_has_no_scheme_test() {
  assert link.fetchable("hello world://x")
    == Error("That does not start with https://: \"hello world://x\"")
}

pub fn prose_is_refused_test() {
  assert link.fetchable("what was that page called")
    == Error("That does not start with https://: \"what was that page called\"")
}

pub fn markdown_is_a_title_and_the_url_it_came_from_test() {
  assert link.markdown("Getting Started", "https://example.com/start")
    == "[Getting Started](https://example.com/start)"
}

pub fn a_title_is_normalised_on_its_way_into_the_note_test() {
  assert link.markdown("Don\u{2019}t Stop \u{2014} Ever", "https://example.com")
    == "[Don't Stop -- Ever](https://example.com)"
}

pub fn a_url_with_parentheses_is_pasted_as_it_came_test() {
  assert link.markdown(
      "Mercury",
      "https://en.wikipedia.org/wiki/Mercury_(planet)",
    )
    == "[Mercury](https://en.wikipedia.org/wiki/Mercury_(planet))"
}

pub fn a_title_keeps_its_own_brackets_test() {
  assert link.markdown("[Guide] Getting Started", "https://example.com")
    == "[[Guide] Getting Started](https://example.com)"
}
