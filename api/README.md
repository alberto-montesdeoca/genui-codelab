# api

Dart Frog backend that runs the A2UI agents and streams their answers to the
app. The Gemini API key lives here, not in the app.

## Run it

Put the key in `api/.env`, which git ignores:

```sh
cd api
cp .env.example .env # then set GEMINI_API_KEY
dart_frog dev
```

The server reads `.env` from the folder it starts in. A variable that is
already exported wins over the file, which is how to set the key where there
is no file. The server does not start without `GEMINI_API_KEY`.

## Agents

A client picks an agent by id when it creates a session.

| Id | Mode | Catalog |
| --- | --- | --- |
| `ui-generator` | canvas: no history, no retries | basic |
| `chat` | chat: history and up to 3 retries | basic |
| `travel` | chat: history and up to 3 retries | travel booking |

## Routes

| Method | Route | Response |
| --- | --- | --- |
| `POST` | `/v1/sessions` with `{"agentId": "chat"}` | `201` with `{"sessionId": "..."}` |
| `POST` | `/v1/sessions/[id]/messages` with `{"text": "..."}` | NDJSON |
| `POST` | `/v1/sessions/[id]/actions` with an A2UI `ActionMessage` | NDJSON |
| `POST` | `/v1/sessions/[id]/reset` | `204` |
| `DELETE` | `/v1/sessions/[id]` | `204` |

An unknown session is a `404`. A session takes one turn at a time: a message,
action or reset that arrives while it is still answering is a `409`. A message
must have 1 to 8000 characters. If the client disconnects, the turn ends when
the model next produces something, and that user message is not kept in the
chat history.

Sessions live in memory, so they are lost when the server restarts. The store
keeps at most 1000 and drops the oldest first. The routes have no
authentication, so run the server only where you trust the callers.

When the model itself fails, the client only gets `MODEL_ERROR` with a generic
message. The detail goes to the server's standard error.

### The NDJSON stream

One JSON event per line, as the model answers. The events come from the
`genui_api` package:

- `text`: the model's prose.
- `a2ui`: one A2UI message.
- `reset`: chat only. A retry is coming, so drop the answer so far.
- `error`: the answer failed. It carries the valid events that were ready.
- `done`: the end of the answer. It comes last, also after an `error`.

Try it with `curl -N`, which shows each line as it arrives:

```sh
curl -s -X POST localhost:8080/v1/sessions -d '{"agentId": "chat"}'
curl -N -X POST localhost:8080/v1/sessions/<id>/messages -d '{"text": "a login form"}'
```

## Tests

```sh
dart test
```
