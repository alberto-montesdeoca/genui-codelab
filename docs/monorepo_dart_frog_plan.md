# Plan: monorepo with a Dart Frog backend for `a2ui_agent`

## Current state

- `a2ui_agent` is used by two widgets. `TravelBooking` reuses the chat.
  - **Canvas** (`apps/genui_flutter/lib/a2ui_generator_canvass/view/a2ui_generator_canvass.dart`): sends a single prompt with no history (`geminiGenerate`). It keeps a `RendererState` so each turn updates the surfaces of earlier turns. On failure it shows the error and the partial results; it **does not retry**. "Back" deletes the surfaces and creates a new state.
  - **Chat** (`apps/genui_flutter/lib/a2ui_generator_chat/view/a2ui_generator_chat.dart`): sends the full history, where the model's answers are stored raw, A2UI blocks included. Each turn has its own renderer. On failure it retries up to 3 times, showing the model its failed answer and the error. Component actions are sent as a hidden user message: `Action "<name>" from surface <id>: <json>`.
- The Gemini call lives in `apps/genui_flutter/lib/gemini/gemini_generate.dart`. The API key comes in through `--dart-define`, so it ends up inside the binary. Moving the call to the backend fixes that.
- `a2ui_agent` is pure Dart: it depends on `a2ui_core` and `antlr4`, and its only `dart:io` use sits behind a conditional import. It can run on a server unchanged.
- `a2ui_core` ships a pure-Dart basic catalog, `BasicCatalog.v1_0()`, which works as a `CatalogApi` for `CatalogConfig`.
- `ComponentImplementation` (from `a2ui_flutter`) extends `ComponentApi` and only adds `builder`, so the schemas can be separated from the widgets.
- The travel catalog (`apps/genui_flutter/lib/travel_booking/catalog/travel_catalog.dart`) mixes schemas and widgets, and takes `BasicComponents.column/row/text/button` and `BasicComponents.api.definitions` from `a2ui_flutter`.

## Target layout

```text
genui_codelab/
├── pubspec.yaml                 # pub workspace root
├── apps/genui_flutter/          # the current Flutter app (git mv)
├── api/                         # Dart Frog backend
└── packages/
    ├── genui_api/               # pure Dart: protocol events + streaming HTTP client
    └── travel_catalog_api/      # pure Dart: the travel catalog without widgets
```

## Design decisions

1. **The server parses the model's answer** with `A2uiRequestProcessor` and streams **NDJSON** (one JSON event per line) instead of raw text. NDJSON was chosen over SSE because `EventSource` does not support POST, so a parser would have to be written anyway. The events are:
   - `text`: the model's prose,
   - `a2ui`: one A2UI message as JSON,
   - `reset`: **chat only**; a retry is coming, so the client drops the turn and creates a new renderer,
   - `error`: carries the partial results that were valid,
   - `done`: end of the answer.

   The client keeps only `a2ui_core` and `a2ui_flutter`.
2. **Named agents on the server:** `ui-generator` (canvas), `chat` and `travel`. Each agent has a fixed role, mode and catalog, so the client only sends the agent id. Sending `A2uiRendererCapabilities` is not needed. It remains an option if the codelab wants to teach catalog negotiation; in that case, send it with `includeInlineCatalogs: false`.
3. **Each mode behaves as it does today:**
   - **Canvas:** no history, no retries. The server keeps the session's `RendererState`. "Back" maps to `POST /v1/sessions/[id]/reset`.
   - **Chat / travel:** the server keeps the history with the model's raw answers, retries up to 3 times and emits `reset` before each retry.
4. **In-memory sessions.** Enough for a codelab; does not work with multiple instances.
5. **Actions use the A2UI types.** The client sends `ActionMessage(...).toJson()` (from `a2ui_core`), with no custom DTO. The server handles it with `RendererToAgentMessageProcessor` (from `a2ui_agent`). If `onAction` returns `false`, the action goes to the model's turn in the same text format used today. The same path also prepares support for `callAgentFunction`.
5b. **A session speaks one A2UI protocol.** `POST /v1/sessions` takes an optional `"protocol": "0.9" | "1.0"`. A missing field means `"1.0"`, and any other value, or a non-string, is a `400` with an `error` text. The server builds the agents of the session's protocol when it creates the session (basic catalog `BasicCatalog.v0_9()` or `v1_0()`, travel catalog `travelCatalogApi(protocol:)`), and the session keeps its agent. A `1.0` session streams `"version": "1.0"` messages and reads v1.0 actions with `RendererToAgentMessageProcessor`. A `0.9` session streams `"version": "v0.9"` messages and reads v0.9 or v0.9.1 `action` envelopes (parsed with `RendererToAgentMessage.fromJson`, since that processor only reads v1.0); a message of the other protocol gets an `error` event. Flutter keeps `1.0`; the Android app asks for `0.9`, the protocol of `androidx.a2ui`.
6. **The server owns the catalogs.** It registers `BasicCatalog.v1_0()` and the catalog from `travel_catalog_api`. Client and server share that package, so the travel catalog id (`travel-booking/v1`) cannot differ between them. Catalogs are matched by id only, and a mismatch makes the matching fail.
7. **API key:** read once from `GEMINI_API_KEY` at startup, in Dart Frog's custom `main.dart`. If it is missing, the server does not start. Dart Frog does not read `.env` on its own, so `main.dart` loads `api/.env` with the `dotenv` package; an exported variable wins over the file.

### Dart Frog routes

| Method | Route | Response |
| --- | --- | --- |
| `POST` | `/v1/sessions` (`{agentId, protocol?}`) | JSON with the session id |
| `POST` | `/v1/sessions/[id]/messages` | NDJSON |
| `POST` | `/v1/sessions/[id]/actions` (`ActionMessage`) | NDJSON |
| `POST` | `/v1/sessions/[id]/reset` | 204 (canvas) |
| `DELETE` | `/v1/sessions/[id]` | 204 |

## Phases

Each phase is a pull request that can be merged on its own.

### 0. Feasibility spikes (before moving anything)

- Create a minimal Dart Frog project inside a pub workspace and try `dart_frog dev` and `dart_frog build`. If it fails, `api/` stays outside the workspace and uses `path:` dependencies (not needed, see Results).
- Check that Dart Frog's `Response.stream` sends each NDJSON line without waiting for the end, with `curl -N`.
- Run the CI spell check on this document: it checks every `**/*.md` with English-only dictionaries, so terms such as `NDJSON` may need to go into `words` in `.github/cspell.json`.

**Results (done):**

- **Pub workspace: works.** A root `pubspec.yaml` with `workspace:`, plus `resolution: workspace` in `api/` and a sibling pure Dart package, resolves with one `dart pub get`. `dart_frog dev` runs and hot reload is enabled. `dart_frog build` bundles the workspace package into `build/.dart_frog_path_dependencies/` and writes a `pubspec_overrides.yaml` that sets `resolution: null`. The built server starts and serves requests. So `api/` **stays inside the workspace**; the `path:` fallback is not needed. Tested with Dart SDK 3.13.7, Dart Frog CLI 1.2.16 and `dart_frog` 1.2.8.
- **Streaming: works only with `bufferOutput: false`.** With the default (`true`), five NDJSON lines sent one second apart all reached `curl -N` at the end, in both `dart_frog dev` and the built server. With `Response.stream(bufferOutput: false)` each line arrived on time in both. **Phase 3 must pass `bufferOutput: false` on every NDJSON response**, and a route test should assert it.
- **Spell check: 4 unique unknown words (13 occurrences), none of them `NDJSON`.** Added `antlr`, `codelab`, `genui` and `googleai` to `words` in `.github/cspell.json`.

### 1. Monorepo skeleton, no behavior change

- `git mv` the app to `apps/genui_flutter/`.
- Root `pubspec.yaml` with `workspace:`, and `resolution: workspace` in each package.
- `.vscode/launch.json`: add `"cwd": "apps/genui_flutter"`, because `--dart-define-from-file=.env` is a relative path.
- Update `.idea/runConfigurations` and `.github/workflows/main.yaml` (`working_directory`).
- Check: tests and `flutter run` work as before.

### 2. Extract `travel_catalog_api` (pure Dart)

- A `Catalog<ComponentApi, …>` with:
  - the schemas of `OptionsCard`, `DatePickerField`, `BookingForm` and `BookingConfirmation`;
  - `Column`, `Row`, `Text` and `Button` taken from `BasicCatalog.v1_0().components`, not from `a2ui_flutter`'s `BasicComponents`;
  - the catalog's id, instructions and definitions.
- The app builds its `CatalogImplementation` from that catalog, adding the widget builders.
- Tests: the package catalog and the app catalog have the same id and the same schemas.

### 3. Dart Frog backend in `api/`

- A custom `main.dart`: reads `GEMINI_API_KEY` and creates `GeminiClient` (with `googleai_dart`) and `SessionStore`.
- `AgentService`, with one mode per agent:
  - canvas: one `RendererState` per session, no retries;
  - chat: history and the retry loop with `feedback`, emitting `reset`.
- `RendererToAgentMessageProcessor` for actions.
- CORS middleware for web.
- `genui_api` package: the NDJSON events with their JSON. Used by both server and client.
- Every NDJSON route returns `Response.stream(bufferOutput: false)`, as the phase 0 results require.
- Route and service tests with `mocktail`, faking Gemini. They must assert that NDJSON responses use `bufferOutput: false`, that `reset` comes before each retry and retries stop at 3, and that canvas never retries.

### 4. Client integration

- HTTP client in `genui_api`. On web it uses `fetch_client`, because `BrowserClient` uses XHR and waits for the whole response.
- The widgets replace the `generate` typedef with a `Stream<AgentEvent>`, and actions are sent as `ActionMessage`.
- Remove `a2ui_agent` and `googleai_dart` from the app; `API_BASE_URL` comes in per flavor.
- Platforms:
  - **Android:** add the `INTERNET` permission to the `main` manifest (today it is only in `debug/` and `profile/`), and a `network_security_config` that allows `http://10.0.2.2` in development.
  - **macOS:** add `com.apple.security.network.client` to `DebugProfile.entitlements` and `Release.entitlements`. Neither has it today.
  - **iOS:** `localhost` works in the simulator. A local network IP needs `NSAllowsLocalNetworking`.
- Widget tests with a fake client, to pass CI's coverage gate. These widgets have no tests today. Cover a session 404, an `error` event with partial results, and a `reset` mid-stream.

### 5. CI and docs

- A job for `api/` and `packages/` (format, analysis and tests with coverage, enforcing a threshold like the app's) with filtered `paths`.
- Move `.env.example` to `api/`. The README explains how to start `dart_frog dev` and the app.

### Optional (separate pull request)

- Move the widgets' logic to Cubits, with an `AgentRepository` following VGV's layers. Not needed to move the agent to the server.

## Risks

- **Dart Frog and pub workspaces:** settled in phase 0 for `api/` plus a pure Dart package; adding the Flutter app as a workspace member is verified in phase 1.
- **Retries while streaming in the chat:** the client has already painted surfaces when `reset` arrives. Test that no orphan surfaces remain.
- **In-memory sessions are lost when the server restarts:** the client must handle a session 404 by creating a new session.
- **Hello A2UI:** this demo does not use the agent, so it stays as it is.
