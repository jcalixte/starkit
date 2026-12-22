//// The entry point the Shelf invokes.
////
////   describe                  → every manifest, as a bare JSON array
////   run <keyword> <payload>   → a JSON object: the Effects one Script decided on, or a Refusal
////
//// Shelf-owned: vendored into ~/.starkit and overwritten on every install.

import gleam/dynamic/decode.{type Decoder}
import gleam/javascript/promise.{type Promise}
import gleam/json.{type Json}
import gleam/list
import registry
import starkit.{
  type Asking, type Context, type Effect, type Need, type Script, type Side,
  Asks, Bottom, Browse, Context, Copy, Decides, Fetching, Kill, Left, Notify,
  Open, Paste, Right, RunningApps, Script, Seat, Top,
}

pub fn describe() -> String {
  registry.all() |> json.array(of: manifest) |> json.to_string
}

/// A Promise even when nothing here is asynchronous: Gleam cannot return a String down one branch
/// and a Promise down another.
pub fn run(keyword: String, payload: String) -> Promise(String) {
  case find(keyword) {
    Error(why) -> promise.resolve(refusal(why))
    Ok(script) ->
      case json.parse(payload, payload_decoder()) {
        Error(_) ->
          promise.resolve(refusal(
            "The payload for \""
            <> keyword
            <> "\" is not the shape the Shelf promised.",
          ))
        Ok(#(input, context)) -> decide(script, input, context)
      }
  }
  |> promise.map(json.to_string)
}

/// Pattern-matched, not reached through `script.run`: that is the one field the two constructors
/// do not share a type for.
fn decide(script: Script, input: String, context: Context) -> Promise(Json) {
  case script {
    Script(run: run, ..) -> promise.resolve(answer(run(input, context)))
    Fetching(run: run, ..) -> promise.map(run(input, context), answer)
  }
}

fn answer(effects: List(Effect)) -> Json {
  json.object([#("effects", json.array(effects, of: effect))])
}

/// For the test that pins these bytes against the Swift decoder. Goes through `answer`, as `decide`
/// does, so it cannot drift from a real run.
pub fn encode(effects: List(Effect)) -> String {
  effects |> answer |> json.to_string
}

/// By the canonical Keyword only: the Shelf resolves what was typed before it gets here.
fn find(keyword: String) -> Result(Script, String) {
  case list.find(registry.all(), fn(script) { script.keyword == keyword }) {
    Ok(script) -> Ok(script)
    Error(_) -> Error("No Script answers to the Keyword \"" <> keyword <> "\".")
  }
}

/// Must stay in sync with `Payload` in the Swift half. Undeclared Needs are absent from the payload
/// and decode to their empty value.
fn payload_decoder() -> Decoder(#(String, Context)) {
  use input <- decode.optional_field("input", "", decode.string)
  use running_apps <- decode.optional_field(
    "running_apps",
    [],
    decode.list(decode.string),
  )
  decode.success(#(input, Context(running_apps:)))
}

fn manifest(script: Script) -> Json {
  json.object([
    #("keyword", json.string(script.keyword)),
    #("name", json.string(script.name)),
    #("other_keywords", json.array(script.other_keywords, of: json.string)),
    #("needs", json.array(script.needs, of: need)),
    #("asks", asks(script.asks)),
  ])
}

/// Null, not an empty string: `""` is a question with no label.
fn asks(asking: Asking) -> Json {
  case asking {
    Decides -> json.null()
    Asks(for: question) -> json.string(question)
  }
}

fn need(need: Need) -> Json {
  case need {
    RunningApps -> json.string("running_apps")
  }
}

fn effect(effect: Effect) -> Json {
  case effect {
    Open(app) -> tagged("open", "app", app)
    Browse(url) -> tagged("browse", "url", url)
    Kill(app) -> tagged("kill", "app", app)
    Copy(text) -> tagged("copy", "text", text)
    Paste(text) -> tagged("paste", "text", text)
    Seat(on) -> tagged("seat", "side", side(on))
    Notify(message) -> tagged("notify", "message", message)
  }
}

fn side(side: Side) -> String {
  case side {
    Left -> "left"
    Top -> "top"
    Right -> "right"
    Bottom -> "bottom"
  }
}

/// Must stay in sync with `Effect.init(from:)` in the Swift half.
fn tagged(kind: String, field: String, value: String) -> Json {
  json.object([#("kind", json.string(kind)), #(field, json.string(value))])
}

/// `refusal`, not `error`: `error` would collide with Swift's own when the Shelf decodes this.
fn refusal(why: String) -> Json {
  json.object([#("refusal", json.string(why))])
}
