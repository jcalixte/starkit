//// Turns a URL into `[Title](url)` by reading the page's h1, and pastes it.
////
//// The title is found by scanning the HTML without parsing it, and gets some pages wrong: those
//// are pinned in the test suite.

import gleam/fetch
import gleam/http/request
import gleam/int
import gleam/javascript/promise.{type Promise}
import gleam/list
import gleam/result
import gleam/string
import starkit.{type Effect, type Script, Asks, Fetching, Notify, Paste}
import text

pub fn script() -> Script {
  Fetching(
    keyword: "link",
    name: "Link from url",
    other_keywords: [],
    needs: [],
    asks: Asks(for: "URL"),
    run: fn(input, _context) { decide(input) },
  )
}

fn decide(input: String) -> Promise(List(Effect)) {
  case string.trim(input) {
    "" ->
      promise.resolve([Notify("Paste a URL, or type one after the Keyword.")])
    typed ->
      case fetchable(typed) {
        Error(why) -> promise.resolve([Notify(why)])
        Ok(url) -> {
          use fetched <- promise.map(page_at(url))
          case fetched {
            Error(why) -> [Notify(why)]
            Ok(html) ->
              case title_in(html) {
                Ok(title) -> [Paste(markdown(title, url))]
                Error(_) -> [Notify("That page has no h1 for Starkit to read.")]
              }
          }
        }
      }
  }
}

/// https only: a title read over cleartext can be chosen by anything on the path, and it is written
/// into a note verbatim.
pub fn fetchable(input: String) -> Result(String, String) {
  let url = string.trim(input)

  case scheme_of(url) {
    Ok("https") -> Ok(url)
    Ok(other) ->
      Error("Starkit reads https links only, and that one is " <> other <> ".")
    Error(_) ->
      Error("That does not start with https://: " <> string.inspect(url))
  }
}

fn scheme_of(url: String) -> Result(String, Nil) {
  use #(scheme, rest) <- result.try(string.split_once(url, "://"))
  let scheme = string.lowercase(scheme)

  case scheme != "" && rest != "" && spelled_like_a_scheme(scheme) {
    True -> Ok(scheme)
    False -> Error(Nil)
  }
}

fn spelled_like_a_scheme(scheme: String) -> Bool {
  scheme
  |> string.to_graphemes
  |> list.all(fn(character) { string.contains(scheme_characters, character) })
}

const scheme_characters = "abcdefghijklmnopqrstuvwxyz0123456789+-."

/// Brackets in a title are not escaped, so an unbalanced one breaks the link: a known limit.
pub fn markdown(title: String, url: String) -> String {
  "[" <> text.normalise(title) <> "](" <> url <> ")"
}

pub fn title_in(html: String) -> Result(String, Nil) {
  use inside <- result.try(first_h1(html))

  case
    inside
    |> without_tags
    |> decoded
    |> squeezed
  {
    // A h1 holding only a logo, or nothing at all.
    "" -> Error(Nil)
    title -> Ok(title)
  }
}

/// Takes the first h1 and not the best one, so a page whose masthead is a h1 pastes the site's
/// name. A known limit, pinned in the tests.
fn first_h1(html: String) -> Result(String, Nil) {
  use #(_, after_name) <- result.try(string.split_once(html, "<h1"))

  case ends_the_name(after_name) {
    // `<h1group` and the like: keep looking past the false start.
    False -> first_h1(after_name)
    True -> {
      use #(_attributes, inside) <- result.try(string.split_once(
        after_name,
        ">",
      ))
      use #(title, _) <- result.try(string.split_once(inside, "</h1"))
      Ok(title)
    }
  }
}

/// `<h1>`, `<h1 class=…>` and `<h1/>` are the tag; anything else is a longer name.
fn ends_the_name(rest: String) -> Bool {
  case string.first(rest) {
    Ok(">") | Ok(" ") | Ok("\n") | Ok("\r") | Ok("\t") | Ok("/") -> True
    _ -> False
  }
}

/// An unclosed tag takes the rest of the text with it.
fn without_tags(html: String) -> String {
  case string.split_once(html, "<") {
    Error(_) -> html
    Ok(#(before, rest)) ->
      case string.split_once(rest, ">") {
        Error(_) -> before
        Ok(#(_tag, after)) -> before <> without_tags(after)
      }
  }
}

/// `&amp;` must be decoded last: first, it would turn `&amp;lt;` into `&lt;` and then into a literal
/// `<`.
fn decoded(text: String) -> String {
  text
  |> string.replace("&lt;", "<")
  |> string.replace("&gt;", ">")
  |> string.replace("&quot;", "\"")
  |> string.replace("&apos;", "'")
  |> string.replace("&#39;", "'")
  |> string.replace("&nbsp;", " ")
  |> string.replace("&amp;", "&")
}

const non_breaking_space = "\u{00A0}"

fn squeezed(text: String) -> String {
  text
  |> string.replace("\n", " ")
  |> string.replace("\r", " ")
  |> string.replace("\t", " ")
  |> string.replace(non_breaking_space, " ")
  |> single_spaced
  |> string.trim
}

fn single_spaced(text: String) -> String {
  case string.contains(text, "  ") {
    False -> text
    True -> single_spaced(string.replace(text, "  ", " "))
  }
}

fn page_at(url: String) -> Promise(Result(String, String)) {
  case request.to(url) {
    // Nearly unreachable: `fetchable` has already required an https scheme.
    Error(_) -> promise.resolve(Error("Starkit could not read that as a URL."))
    Ok(asked) -> {
      use sent <- promise.await(fetch.send(asked))
      case sent {
        // Offline, DNS, TLS, a captive portal: indistinguishable from here.
        Error(_) -> promise.resolve(Error("That page is not reachable."))
        Ok(response) -> {
          use read <- promise.await(fetch.read_text_body(response))
          promise.resolve(case read {
            Error(_) -> Error("That page could not be read as text.")
            Ok(body) ->
              case body.status {
                status if status >= 200 && status < 300 -> Ok(body.body)
                404 -> Error("There is no page at that URL.")
                401 | 403 -> Error("That page will not answer Starkit.")
                other ->
                  Error("That site answered " <> int.to_string(other) <> ".")
              }
          })
        }
      }
    }
  }
}
