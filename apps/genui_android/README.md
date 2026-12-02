# GenUI Codelab for Android

A native Kotlin and Jetpack Compose app at parity with [`apps/genui_flutter`](../genui_flutter). It renders A2UI with the official `androidx.a2ui` libraries and talks to the same Dart Frog backend ([`api/`](../../api/README.md)).

| Demo | What it does |
|---|---|
| Hello A2UI | Renders a hand-written v0.9 form; a Snackbar greets you on submit. |
| Generator: canvas | Gemini builds one UI from a prompt. Back (app bar or system) clears it and keeps the prompt. |
| Generator: chat | Every answer carries text and new UI; component actions go back to the agent. |
| Travel booking | The chat with our own components (`OptionsCard`, `DatePicker`, `BookingForm`, `BookingConfirmation`). |

## Modules

- `:app`: the shell, navigation (Navigation 3), Hilt, the A2UI bridge and the four screens.
- `:agent-api`: the HTTP/NDJSON client, a port of `packages/genui_api`.
- `:travel-catalog`: the travel components as an `A2uiCatalog` with id `travel-booking/v1`.

## Prerequisites

- JDK 21 or newer (Robolectric needs it for platform 37) and the Android SDK (platform 37). `local.properties` points at the SDK.
- The backend running: `cd api && dart_frog dev` with `GEMINI_API_KEY` in `api/.env`.

## Run it

```sh
cd apps/genui_android
./gradlew installDevelopmentDebug
```

Flavors (dimension `environment`):

| Flavor | applicationId | API base URL | Cleartext |
|---|---|---|---|
| development | `com.verygoodventures.genui_codelab.dev` | `http://10.0.2.2:8080` | allowed |
| staging | `com.verygoodventures.genui_codelab.stg` | placeholder `https://`, set with `-PapiBaseUrl` | no |
| production | `com.verygoodventures.genui_codelab` | placeholder `https://`, set with `-PapiBaseUrl` | no |

`-PapiBaseUrl=<url>` overrides the address of every flavor, for example `./gradlew installStagingDebug -PapiBaseUrl=https://api.example.com`. The app refuses an empty address, and a non-https one unless the flavor allows it.

**Emulator**: `10.0.2.2` is the host machine, so the development flavor works as is.
**Device**: forward the port with `adb reverse tcp:8080 tcp:8080` and build with `-PapiBaseUrl=http://localhost:8080`, or point `-PapiBaseUrl` at a reachable https server.

## Why protocol 0.9

The Flutter app speaks A2UI 1.0. `androidx.a2ui` 1.0.0-alpha02 implements v0.9 only, and 1.0 support waits for AndroidX. So the backend serves both: `POST /v1/sessions` takes an optional `"protocol": "0.9" | "1.0"` (1.0 when missing), and the Android app asks for `"0.9"`. See [docs/monorepo_dart_frog_plan.md](../../docs/monorepo_dart_frog_plan.md).

`androidx.a2ui` is alpha: expect API changes on upgrade. The tests pin the contract with the backend, since they read the files the Dart tests generate (`app/src/test/resources/a2ui/v0_9/transcript.ndjson`, `travel-catalog/src/test/resources/travel_catalog_v0_9.json`). To refresh them after a backend change: `UPDATE_ANDROID_FIXTURES=1 dart test test/src/android_fixtures_test.dart` in `api/`.

Two library gaps the app works around: the renderer overflows the stack on a component that contains itself (`CycleGuard` rejects it first), and a component scope is a new object per composition (the chat provides `LocalConfettiKey` so confetti fires once per confirmation).

## Tests and checks

```sh
cd apps/genui_android
./gradlew spotlessCheck :app:lintDevelopmentDebug :travel-catalog:lintDebug \
  :agent-api:test :travel-catalog:testDebugUnitTest :app:testDevelopmentDebugUnitTest \
  jacocoTestCoverageVerification licensee \
  assembleDevelopmentDebug assembleStagingDebug assembleProductionDebug
```

- `spotlessApply` formats the code (ktlint).
- Lint treats warnings as errors, and every string in `values/` needs a `values-es/` entry.
- Coverage gates: `:agent-api` 100%, `:travel-catalog` and `:app` 80%.
- `licensee` fails on a dependency whose licence is not allowed.
- CI: [`.github/workflows/android.yaml`](../../.github/workflows/android.yaml).
