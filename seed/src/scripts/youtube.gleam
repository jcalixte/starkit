//// Turns a YouTube link into the note a video gets written down as, and pastes it.
////
//// `@[youtube](<id>)` is an embed the note-taking side understands. The note's shape is carried
//// over from the Script Kit script this replaces: old and new notes have to read as one set.

import gleam/dynamic/decode
import gleam/fetch
import gleam/http/request
import gleam/int
import gleam/javascript/promise.{type Promise}
import gleam/json
import gleam/list
import gleam/result
import gleam/string
import starkit.{type Effect, type Script, Asks, Fetching, Notify, Paste}
import text

pub fn script() -> Script {
  Fetching(
    keyword: "youtube",
    name: "Youtube",
    other_keywords: ["yt"],
    needs: [],
    asks: Asks(for: "YouTube URL"),
    run: fn(input, _context) { decide(input) },
  )
}

/// Base64url.
const id_characters =
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

/// YouTube IDs are always eleven characters.
const id_length = 11

const path_markers = ["youtu.be/", "/shorts/", "/embed/", "/live/", "/v/"]

type Video {
  Video(title: String, channel: String)
}

fn decide(input: String) -> Promise(List(Effect)) {
  case video_id(input) {
    Error(_) -> promise.resolve([Notify(nothing_to_go_on(input))])
    Ok(id) -> {
      use found <- promise.map(video_of(id))
      case found {
        Ok(video) -> [Paste(markdown(video.title, video.channel, id))]
        Error(why) -> [Notify(why)]
      }
    }
  }
}

pub fn video_id(input: String) -> Result(String, Nil) {
  let trimmed = string.trim(input)
  case is_id(trimmed) {
    True -> Ok(trimmed)
    False -> from_url(trimmed)
  }
}

/// An embed, a blank line, then the title and the channel. A timestamp (`?t=42`) is dropped.
pub fn markdown(title: String, channel: String, id: String) -> String {
  "@[youtube](" <> id <> ")\n\n- " <> text.normalise(title) <> " | " <> channel
}

fn from_url(url: String) -> Result(String, Nil) {
  let #(path, query) =
    url
    |> before("#")
    |> split_at("?")

  let path = after_scheme(path)
  case is_youtube(host_of(path)) {
    False -> Error(Nil)
    True ->
      from_query(query)
      |> result.lazy_or(fn() { from_path(path) })
      |> result.try(confirm)
  }
}

/// Split on `&` first: searching the query for `v=` as text finds it inside `sv=` too.
fn from_query(query: String) -> Result(String, Nil) {
  query
  |> string.split("&")
  |> list.find_map(fn(pair) {
    case string.split_once(pair, "=") {
      Ok(#("v", value)) -> Ok(value)
      _ -> Error(Nil)
    }
  })
}

fn from_path(path: String) -> Result(String, Nil) {
  list.find_map(path_markers, fn(marker) {
    case string.split_once(path, marker) {
      Ok(#(_, rest)) -> Ok(before(rest, "/"))
      Error(_) -> Error(Nil)
    }
  })
}

/// Matched loosely on purpose: `youtu.be`, `youtube.com`, `m.`, `www.` and `music.` are all real.
/// The ID is validated either way.
fn is_youtube(host: String) -> Bool {
  string.contains(host, "youtu")
}

fn host_of(path: String) -> String {
  before(path, "/")
}

fn after_scheme(url: String) -> String {
  case string.split_once(url, "://") {
    Ok(#(_, rest)) -> rest
    Error(_) -> url
  }
}

fn before(text: String, separator: String) -> String {
  case string.split_once(text, separator) {
    Ok(#(start, _)) -> start
    Error(_) -> text
  }
}

fn split_at(text: String, separator: String) -> #(String, String) {
  case string.split_once(text, separator) {
    Ok(#(start, rest)) -> #(start, rest)
    Error(_) -> #(text, "")
  }
}

fn confirm(candidate: String) -> Result(String, Nil) {
  case is_id(candidate) {
    True -> Ok(candidate)
    False -> Error(Nil)
  }
}

fn is_id(candidate: String) -> Bool {
  string.length(candidate) == id_length
  && candidate
  |> string.to_graphemes
  |> list.all(fn(character) { string.contains(id_characters, character) })
}

fn video_of(id: String) -> Promise(Result(Video, String)) {
  case request.to(oembed_url(id)) {
    Error(_) ->
      promise.resolve(Error("Starkit could not build a request for that ID."))
    Ok(asked) -> {
      use sent <- promise.await(fetch.send(asked))
      case sent {
        // Offline, DNS, TLS, a captive portal: indistinguishable from here.
        Error(_) -> promise.resolve(Error("YouTube is not reachable."))
        Ok(response) -> {
          use read <- promise.await(fetch.read_text_body(response))
          promise.resolve(case read {
            Error(_) -> Error("YouTube's answer could not be read.")
            Ok(body) -> video_in(body.status, body.body)
          })
        }
      }
    }
  }
}

/// `author_name` is oEmbed's word for the channel.
fn video_decoder() -> decode.Decoder(Video) {
  use title <- decode.field("title", decode.string)
  use channel <- decode.field("author_name", decode.string)
  decode.success(Video(title:, channel:))
}

/// oEmbed takes the watch URL as a percent-encoded parameter.
fn oembed_url(id: String) -> String {
  "https://www.youtube.com/oembed?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3D"
  <> id
  <> "&format=json"
}

fn video_in(status: Int, body: String) -> Result(Video, String) {
  case status {
    200 ->
      json.parse(body, video_decoder())
      |> result.replace_error("YouTube answered without a title.")
    // oEmbed answers 400 to a well-formed ID that belongs to nothing.
    400 | 401 | 403 | 404 ->
      Error("That video is private, deleted, or not a video at all.")
    other -> Error("YouTube answered " <> int.to_string(other) <> ".")
  }
}

fn nothing_to_go_on(input: String) -> String {
  case string.trim(input) {
    "" -> "Paste a YouTube link, or type one after the Keyword."
    typed ->
      "That does not look like a YouTube link or an ID: "
      <> string.inspect(typed)
  }
}
