# Specifikace: Přepis klienta do Flutteru (Android + Web)

Status: Draft · Vznik: 2026-12-06 · Metodika: skill
[`migration-webapp-to-flutter`](https://github.com/senasdev/migration-webapp-to-flutter) v1.0.0
(`SKILL.md` + `references/*`) · Realizace: menší model, krok po kroku (F0–F15)

Cíl: nový klient ve Flutteru pro **Android** a **Web**, který nahradí React UI.
Backend (TanStack Start/Nitro, SQLite, auth, AI chat, MCP, uploady) **zůstává**
a dostane jen tenkou REST vrstvu `/api/v1`. React web běží beze změny po celou
dobu migrace.

---

## 0. Jak s plánem pracovat (pro implementujícího agenta)

Čti vždy **§0–§4** a potom **jen krok, na kterém pracuješ**. Kroky jsou psané tak,
aby šly dělat samostatně a v uvedeném pořadí.

### 0.1 Pravidla

1. **Jeden krok = jeden commit** na větvi `feat/flutter-migration` (založ ji z `main`
   v kroku F1). Zpráva: `feat(flutter): F<n> <krátký popis>` anglicky. Nepushuj, nemerguj
   a neotevírej PR bez pokynu člověka. Push na `main` = produkční deploy (viz `specs/deploy.md`).
2. Krok označený **👤** potřebuje člověka (instalace systémových balíčků, rozhodnutí,
   secrets, deploy). Připrav, co jde, a zastav se s konkrétní otázkou.
3. **Zastav se a zeptej**, když: příkaz selže dvakrát po sobě; potřebuješ změnit existující
   kontrakt (server functions, tvar dat, DB schéma); potřebuješ závislost, která není v §4.3;
   test padá a nevíš proč; krok by vyžadoval zásah mimo soubory, které uvádí.
4. **Nikdy:** needituj `src/routeTree.gen.ts` (generuje se); neměň React UI (`src/components/**`,
   `src/routes/_authenticated/**`, `login.tsx`, `register.tsx`) ani server functions v `src/server/**`;
   nesahej na DB schéma a migrace; necommituj secrets, `.env`, keystore ani `android/key.properties`;
   nepřidávej Provider/Riverpod/BLoC/Redux (pravidlo skillu, stačí `StatefulWidget` + `ChangeNotifier`).
5. Komentáře v kódu: anglicky, jen _proč_, žádné odkazy na kroky plánu (`F7`) ani na tento dokument.
   Identifikátory anglicky. Dokumentace (tento soubor, `PROGRESS.md`) česky.
6. Po každém kroku: odškrtni ho v §11, aktualizuj řádek `flutter-migration` v `specs/PROGRESS.md`
   a do „Odchylky od plánu“ v §11 zapiš všechno, co jsi udělal jinak než plán (a proč).
7. Flutter ve WSL běží jako root přes snap. Hláška `Woah! You appear to be trying to run flutter as root`
   je očekávaná, ignoruj ji. Analytiku vypni jednou: `flutter --disable-analytics`.

### 0.2 Ověřovací příkazy

| Oblast  | Příkaz (z kořene repa)                                                                 |
| ------- | -------------------------------------------------------------------------------------- |
| Backend | `npm run lint && npx tsc --noEmit && npm run test`                                     |
| Flutter | `cd flutter && dart format --set-exit-if-changed . && flutter analyze && flutter test` |
| Web     | `cd flutter && flutter build web --release --base-href /app/`                          |
| Android | `cd flutter && flutter build apk --debug --dart-define-from-file=env/android-dev.json` |

Krok je hotový, až projdou **všechny** příkazy pro oblasti, kterých se dotkl, a splní se
jeho „Hotovo, když“.

### 0.3 Pravidla ze skillu, která platí v každém kroku

- Migruje se **po featurách**, ne přepisem naráz; React web zůstává funkční.
- Pořadí uvnitř featury: modely → čistá logika → API služba → stav → UI → ověření.
- `lib/domain/` **nesmí importovat Flutter** (`package:flutter/...`), jen čistý Dart.
- Mobile-first: nejdřív compact layout (<600 dp), pak medium (600–839) a expanded (≥840).
  Rozhoduje šířka okna (`MediaQuery.sizeOf`), ne typ zařízení ani orientace.
- Interaktivní prvky ≥ 48 dp, `SafeArea`, funkční text scale 1.3, focus/hover/klávesnice na webu.
- Každé síťové volání má timeout a ošetřené stavy loading / empty / error / success / offline / 401.

---

## 1. Rozsah

### V rozsahu

- Flutter aplikace v `flutter/` v kořeni repa (Android + Web) s plnou funkční paritou
  s React UI (viz inventář §3).
- REST vrstva `/api/v1/*` nad existujícími repozitáři + bearer autentizace pro mobil.
- Doplnění bearer auth do existujících HTTP endpointů (`/api/upload`, `/api/generate-image`,
  `/uploads/*`, `/api/chat*`) bez změny jejich kontraktu pro React web.
- Flutter web servírovaný stávajícím Node serverem na `/app/` (souběžně s React webem).
- Podepsaný release APK + AAB (bez publikace do Google Play).
- Testy: Dart unit/widget testy, Vitest testy pro `/api/v1`, `.http` soubor pro ruční ověření.

### Mimo rozsah

- Přepis backendu, změny DB schématu, změny MCP endpointu (`/api/mcp`).
- iOS, desktop (Linux/Windows/macOS), publikace do Google Play.
- Nové funkce, které web nemá (např. UI pro logování tréninků: dnes jde jen přes AI tool `log_workout`).
- Stránka `/about` (zbytek starter šablony, viz §3).
- Zvuk a odpočet na pozadí při zamčeném telefonu (vyžadovalo by foreground service, viz §12 R5).
- Odstranění React UI: jen checklist v F15, provede se až na rozhodnutí člověka.

---

## 2. Klíčová rozhodnutí

| #   | Oblast         | Rozhodnutí                                                                                                                                                                       | Důvod                                                                                                                                                      |
| --- | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| D1  | Umístění       | Flutter projekt v `flutter/` v kořeni repa (`flutter create flutter`).                                                                                                           | Doporučení skillu; jeden repozitář, sdílené CI.                                                                                                            |
| D2  | WebView shell  | **Bez WebView shellu.** React web (PWA) běží dál, Flutter se staví vedle a nasadí se, až má paritu.                                                                              | Gate skillu: WebView jen když je potřeba appka „od prvního dne“. Tu dnes plní PWA (`manifest.json`, `sw.js`). Odpadá JS bridge a jeho bezpečnostní rizika. |
| D3  | API            | Nové REST endpointy `/api/v1/*`, které volají **stejné repozitáře** jako server functions. Server functions zůstávají beze změny.                                                | Server functions jsou RPC se seroval serializací, z Dartu nepoužitelné. Kontrakty pro React web se nemění (pravidlo skillu).                               |
| D4  | Auth – Android | Bearer: access JWT (15 min) v paměti, refresh JWT (30 dní) ve `flutter_secure_storage`. Refresh s rotací přes `/api/v1/auth/refresh`.                                            | Stejné JWT a stejná DB (`refresh_tokens`) jako cookies, jen jiný transport.                                                                                |
| D5  | Auth – Web     | Cookie: Flutter web běží na stejném originu (`/app/`) a používá stávající HttpOnly cookies (`transport: "cookie"`).                                                              | Refresh token nekončí v JS úložišti (XSS). Žádný CORS. Volba transportu je v kódu `kIsWeb`, ne v konfiguraci.                                              |
| D6  | Stav           | `StatefulWidget` + služby a kontrolery jako `ChangeNotifier` (vestavěné ve Flutteru), `ListenableBuilder`. Žádná state-management knihovna.                                      | Pravidlo skillu.                                                                                                                                           |
| D7  | Routing        | `go_router`, na webu výchozí **hash URL** (`/app/#/admin`).                                                                                                                      | Auth redirect, deep link `?plan=`, tlačítko zpět. Hash strategie nepotřebuje serverový SPA fallback.                                                       |
| D8  | Navigace       | 5 cílů: Workout, Administration, Videos, Assistant, Settings. Compact: `NavigationBar`; medium: `NavigationRail`; expanded: `NavigationRail(extended: true)`.                    | Stejné cíle jako `Header.tsx`, vzory podle skillu (`material3-responsive-flutter.md`).                                                                     |
| D9  | Web dev smyčka | Build do `public/app/` a otevřít `http://localhost:3000/app/index.html` (Vite dev server, stejný origin). `flutter run -d web-server` se nepoužívá.                              | Bez CORS a bez druhého auth režimu. Agent stejně ověřuje testy, ne očima.                                                                                  |
| D10 | Android dev    | Build ve WSL (JDK 17 + Android cmdline-tools ve WSL), instalace přes Windows `adb.exe`. Emulátor nebo telefon volá `http://10.0.2.2:3000` / `adb reverse`.                       | Windows už má Android SDK s `platform-tools` a emulátorem. Gradle z UNC cesty `\\wsl$` je pomalý a nespolehlivý.                                           |
| D11 | Zvuky          | Pípnutí jako WAV assety vygenerované skriptem `flutter/tool/gen_beeps.dart` se stejnými frekvencemi jako `src/utils/audio.ts`, přehrává `audioplayers`.                          | Web je syntetizuje přes WebAudio, Flutter nemá přenositelný oscilátor.                                                                                     |
| D12 | YouTube        | `youtube_player_iframe` (Android + web) a záložně „Open on YouTube“ přes `url_launcher`.                                                                                         | Parita s `YouTubeEmbed.tsx` (klik → přehrávač).                                                                                                            |
| D13 | Offline        | Poslední úspěšný seznam plánů v `shared_preferences`, při síťové chybě se použije cache a ukáže se offline banner. Běžící trénink je uložený lokálně (jako dnes `localStorage`). | Parita s `sw.js` a `OfflineBanner`.                                                                                                                        |
| D14 | Chat           | Flutter mluví stejným AG-UI SSE protokolem s `POST /api/chat`. Nejdřív spike s nahranými fixtures (F11a), pak implementace.                                                      | Endpoint ani perzistence se nemění. Protokol je nejrizikovější část, proto jde jako poslední featura.                                                      |

---

## 3. Inventář funkcí a pořadí migrace (skill, krok 1–2)

Klasifikace: **M** = migrovat nativně · **W** = zůstává jen na webu / backendu · **H** = hybrid

| Funkce                                                                                       | Zdroj (React / server)                                                                  | Klas. | Krok    |
| -------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | ----- | ------- |
| Registrace, přihlášení, odhlášení, držení session                                            | `routes/login.tsx`, `register.tsx`, `components/auth/AuthForm.tsx`, `server/auth.ts`    | M     | F1, F6  |
| Auth guard (`_authenticated`), redirect po loginu                                            | `routes/_authenticated.tsx`, `__root.tsx`                                               | M     | F6      |
| Workout timer (výběr plánu, odpočet, play/pause/stop/skip)                                   | `routes/_authenticated/index.tsx`, `hooks/useWorkoutSession.ts`, `components/workout/*` | M     | F4, F7  |
| Obnova běžícího tréninku po zavření (reconcile)                                              | `useWorkoutSession.ts#reconcile`                                                        | M     | F4, F7  |
| Pípnutí, wake lock, mezerník = play/pause                                                    | `utils/audio.ts`, `hooks/useWakeLock.ts`, `index.tsx`                                   | M     | F7      |
| Galerie médií aktivity + lightbox (obrázky, videa)                                           | `components/workout/CurrentActivityInfo.tsx`, `routes/uploads.$filename.ts`             | M     | F7      |
| Deep link `?plan=<id>` (z AI `start_workout`)                                                | `index.tsx#validateSearch`                                                              | M     | F7, F11 |
| Videa (seznam, přehrávač, odkaz na YouTube)                                                  | `routes/_authenticated/videos.tsx`, `components/YouTubeEmbed.tsx`                       | M     | F8      |
| API tokeny pro MCP (vytvořit, zkopírovat příkaz, revoke)                                     | `routes/_authenticated/settings.tsx`, `server/api-tokens.ts`                            | M     | F9      |
| Přepínač tématu light/dark/auto                                                              | `components/ThemeToggle.tsx`                                                            | M     | F3, F9  |
| Admin: seznam plánů (výběr, nový, smazat, řazení drag & drop)                                | `components/admin/PlansSidebar.tsx`, `hooks/useAdminState.ts`                           | M     | F10a    |
| Admin: editor plánu (meta, aktivity, řazení, přidání, smazání, neuložené změny)              | `components/admin/*`, `useAdminState.ts`                                                | M     | F10b    |
| Admin: média aktivity (upload, foto/video z kamery, AI obrázek)                              | `components/admin/MediaUpload.tsx`, `api.upload.ts`, `api.generate-image.ts`            | M     | F10c    |
| Admin: správa videí                                                                          | `components/admin/VideosAdmin.tsx`, `server/videos.ts`                                  | M     | F10d    |
| AI asistent (stream, thinking, tool calls, approval, náhled plánu, konverzace, výběr modelu) | `components/Chat.tsx`, `routes/api.chat*.ts`, `ai/models.ts`                            | M     | F11     |
| Offline banner + cache plánů                                                                 | `__root.tsx#OfflineBanner`, `public/sw.js`                                              | H     | F12     |
| `/about`                                                                                     | `routes/about.tsx` (text starter šablony)                                               | W     | —       |
| MCP endpoint, AI tools, logování tréninků přes AI                                            | `routes/api.mcp.ts`, `ai/**`                                                            | W     | —       |
| TanStack devtools                                                                            | `__root.tsx`                                                                            | W     | —       |

Pořadí (od nejméně rizikového): backend API (F1–F2) → kostra (F3) → doména (F4) → data/auth
(F5–F6) → workout (F7) → videa (F8) → nastavení (F9) → admin (F10) → chat (F11) → offline a
dotažení (F12) → web nasazení (F13) → Android release (F14) → cutover (F15, 👤).

---

## 4. Architektura

### 4.1 Backend: kontrakt `/api/v1`

**Obecně**

- JSON v obou směrech, data jako ISO 8601 stringy (`Date` se serializuje sám).
- Úspěch je vždy objekt, nikdy holé pole: `{ "plans": [...] }`, `{ "plan": {...} }`.
- Chyba: `{ "error": { "code": "<code>", "message": "<text>", "issues"?: [...] } }`.
  Kódy a statusy: `validation` 400 · `unauthorized` 401 · `forbidden` 403 · `not_found` 404 ·
  `conflict` 409 · `rate_limited` 429 · `internal` 500. `issues` = `zodError.issues`.
- Autentizace každého chráněného endpointu přes `getRequestUser(request)` (§4.1.1).
- Cookie-autentizované požadavky s metodou ≠ GET musí projít kontrolou `Origin` vs. `Host`
  (stejná logika jako `assertSameOrigin` v `src/server/auth.ts`). Bearer požadavky ji nepotřebují.

**4.1.1 Rozpoznání uživatele: `src/auth/request-user.ts` (nový soubor)**

```ts
export type RequestUser = { user: PublicUser; via: 'bearer' | 'cookie' }
export async function getRequestUser(
  request: Request,
): Promise<RequestUser | null>
export function isInvalidBearer(request: Request): boolean // pro WWW-Authenticate
```

- Hlavička `Authorization: Bearer <token>`, kde token **nezačíná** `tap_` → `verifyAccessToken`.
  Platný → `{ user, via: 'bearer' }`. Neplatný nebo expirovaný → `null` **bez** fallbacku na cookie.
  Endpoint pak vrátí 401 s hlavičkou `WWW-Authenticate: Bearer error="invalid_token"`, podle které
  klient pozná, že má obnovit token.
- Bez bearer hlavičky → `getSessionUser()` z `./session` (cookie + silent refresh) → `via: 'cookie'`.
- Tokeny `tap_` (MCP) na `/api/v1` **neplatí**.
- `getSessionUser` se importuje staticky z `./session`. Existující testy mockují `../auth/session`,
  takže cookie větev v nich dál funguje bez úprav mocků.

**4.1.2 Auth endpointy** (logika v `src/auth/auth-service.ts`, viz F1)

| Metoda a cesta                     | Tělo                                                                              | Odpověď 200/201                                                                                                                     | Chyby              |
| ---------------------------------- | --------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- | ------------------ |
| `POST /api/v1/auth/register`       | `{ email, password, transport: "token" \| "cookie" }`                             | 201 · token: `{ user, accessToken, accessTokenExpiresAt, refreshToken, refreshTokenExpiresAt }` · cookie: `{ user }` + `Set-Cookie` | 400, 409, 429      |
| `POST /api/v1/auth/login`          | `{ email, password, transport }`                                                  | 200 · stejně jako register                                                                                                          | 400, 401, 429      |
| `POST /api/v1/auth/refresh`        | token: `{ transport: "token", refreshToken }` · cookie: `{ transport: "cookie" }` | 200 · token: nový pár (rotace, starý jti revokován) · cookie: `{ user }` + nové cookies                                             | 401, 429           |
| `POST /api/v1/auth/logout`         | token: `{ refreshToken }` · cookie: `{}`                                          | 200 `{ ok: true }` (revokuje jti, v cookie režimu smaže cookies)                                                                    | —                  |
| `POST /api/v1/auth/delete-account` | `{ email, password }` (bez session, sdílí limit `login`)                          | 200 `{ ok: true }`; smaže účet, data i nahrané soubory                                                                              | 400, 401, 403, 429 |
| `GET /api/v1/me`                   | —                                                                                 | 200 `{ user }`                                                                                                                      | 401                |

Validace e-mailu a hesla přes `registerSchema` / `loginSchema` (`src/auth/validation.ts`), e-mail
lowercase. Rate limit se **stejnými klíči** jako server functions (`login:<ip>` 10/min,
`register:<ip>` 5/min, `refresh:<ip>` 30/min), aby obě cesty sdílely limit. Login používá
enumeration defense (dummy hash) a registrace klonuje výchozí plány v transakci
(`seedDefaultPlansForOwner`) stejně jako `src/server/auth.ts`. Refresh má detekci reuse:
neaktivní jti → `revokeAllForUser` → 401.

**4.1.3 Datové endpointy**

| Metoda a cesta                       | Tělo / validace                              | Odpověď                                                      | Chyby                             |
| ------------------------------------ | -------------------------------------------- | ------------------------------------------------------------ | --------------------------------- |
| `GET /api/v1/plans`                  | —                                            | `{ plans: TrainingPlan[] }` (pořadí = `position`)            | 401                               |
| `POST /api/v1/plans`                 | `newPlanInput` (`src/db/validation.ts`)      | 201 `{ plan }`                                               | 400, 401                          |
| `GET /api/v1/plans/:planId`          | —                                            | `{ plan }`                                                   | 401, 404                          |
| `PATCH /api/v1/plans/:planId`        | `newPlanInput.partial()` (jako `updatePlan`) | `{ plan }`                                                   | 400, 401, 404                     |
| `DELETE /api/v1/plans/:planId`       | —                                            | `{ id }`                                                     | 401, 404                          |
| `POST /api/v1/plans/reorder`         | `{ orderedIds: string[] }`                   | `{ ok: true }`                                               | 400, 401                          |
| `GET /api/v1/videos`                 | —                                            | `{ videos: Video[] }`                                        | 401                               |
| `POST /api/v1/videos`                | `{ url, title }` (trim, 1–500 / 1–200 znaků) | 201 `{ video }`                                              | 400 (i neplatná YouTube URL), 401 |
| `PATCH /api/v1/videos/:videoId`      | `{ url?, title? }`                           | `{ video }`                                                  | 400, 401, 404                     |
| `DELETE /api/v1/videos/:videoId`     | —                                            | `{ id }`                                                     | 401                               |
| `POST /api/v1/reports`               | `{ mediaId, reason, details? }`              | 201 `{ id }`                                                 | 400, 401, 404, 429                |
| `GET /api/v1/api-tokens`             | —                                            | `{ tokens: ApiTokenSummary[] }`                              | 401                               |
| `POST /api/v1/api-tokens`            | `{ name }` (trim, 1–64)                      | 201 `{ id, token }` (plaintext jen jednou)                   | 400, 401                          |
| `DELETE /api/v1/api-tokens/:tokenId` | —                                            | `{ id }`                                                     | 401                               |
| `GET /api/v1/chat/models`            | —                                            | `{ models: ModelInfo[], defaultModel }` z `src/ai/models.ts` | 401                               |

Mapování výjimek: `PlanNotFoundError` → 404, `ZodError` → 400, `VideoValidationError` → 400,
`video === null` při PATCH → 404, ostatní → 500 a `console.error` (bez tokenů a hesel v logu).

**Tvary DTO** (shodné s `src/domain/*.ts` a repozitáři):

```jsonc
// PublicUser
{ "id": "user-…", "email": "a@b.cz", "role": "user" }
// TrainingPlan
{ "id": "plan-…", "name": "…", "description": "…", "daysPerWeek": 3,
  "activities": [ { "id": "act-…", "name": "…", "duration": 120,
    "type": "exercise" /* | "rest" | "learning" */,
    "sets": 3, "reps": "8-10", "weight": "80 kg", "description": "…",   // vše volitelné
    "media": [ { "id": "media-…", "fileName": "file-….webp", "originalName": "x.jpg",
                 "mimeType": "image/webp", "fileSize": 12345 } ] } ] }
// Video
{ "id": "…", "youtubeId": "dQw4w9WgXcQ", "title": "…", "url": "https://…", "createdAt": "ISO" }
// ApiTokenSummary
{ "id": "…", "name": "Claude Code", "lastUsedAt": "ISO" | null, "createdAt": "ISO" }
// ModelInfo
{ "id": "gpt-4o-mini", "label": "GPT-4o mini", "provider": "openai" }
```

**4.1.4 Existující endpointy, které dostanou bearer auth** (kontrakt beze změny)

`/api/upload` (POST multipart, pole `file`), `/api/generate-image` (POST `{ name, description? }`),
`/uploads/:filename` (GET, Range), `/api/chat` (GET `?sessionId=`, POST SSE),
`/api/chat/sessions` (GET), `/api/chat/sessions/:sessionId` (DELETE). Změna je jen v tom, že
`getSessionUser()` nahradí `(await getRequestUser(request))?.user`. U handlerů bez parametru
(`GET: async () =>`) se přidá `({ request })`.

### 4.2 Flutter: struktura projektu

```text
flutter/
  pubspec.yaml
  analysis_options.yaml          # flutter_lints + prefer_const, avoid_print
  env/
    android-dev.json             # { "API_BASE_URL": "http://10.0.2.2:3000", "APP_ENV": "dev" }
    android-prod.json            # { "API_BASE_URL": "https://<prod-domain>", "APP_ENV": "prod" }  (👤 doména)
    web.json                     # { "API_BASE_URL": "", "APP_ENV": "prod" }  (prázdné = stejný origin)
  assets/
    sounds/beep_low.wav, beep_high.wav, complete.wav
    fonts/                       # volitelně Inter + Outfit (F12)
  tool/gen_beeps.dart            # generátor WAV (čistý Dart, dart:io)
  lib/
    main.dart                    # bootstrap: services → runApp
    app.dart                     # MaterialApp.router, theme, ThemeMode
    config/env.dart              # String.fromEnvironment('API_BASE_URL'), apiBaseUri()
    domain/                      # ČISTÝ DART, žádný import flutter
      user.dart  plan.dart  video.dart  api_token.dart  chat_model_info.dart
      format.dart                # formatTime, formatTotal, formatDuration
      youtube.dart               # parseYouTubeId, youTubeWatchUrl, thumbnailUrl
      admin_rules.dart           # parseDurationField, parseSetsField, defaultNewPlan
      workout_session.dart       # WorkoutState + čisté přechody + reconcile
      uuid.dart                  # uuidV4() z Random.secure
      chat/ ui_message.dart  agui_event.dart  agui_reducer.dart  sse_parser.dart
    data/
      api_client.dart            # http, timeouty, chyby, auth hlavička, retry po refreshi
      api_exception.dart
      token_store.dart           # rozhraní + SecureTokenStore (Android) + NoopTokenStore (web)
      auth_service.dart          # ChangeNotifier: user, status, login/register/logout/bootstrap
      plans_api.dart  videos_api.dart  api_tokens_api.dart  media_api.dart  chat_api.dart
      local_store.dart           # shared_preferences wrapper (klíče v §4.6)
      connectivity_state.dart    # ChangeNotifier: online/offline podle výsledků volání
    features/
      auth/        login_screen.dart  register_screen.dart  auth_form.dart
      workout/     workout_screen.dart  workout_controller.dart  sound_player.dart
                   widgets/ progress_ring.dart  playback_controls.dart  current_activity_info.dart
                            next_activity_card.dart  plan_selector.dart  workout_progress.dart
                            media_gallery.dart  media_lightbox.dart
      videos/      videos_screen.dart  youtube_card.dart
      settings/    settings_screen.dart
      admin/       admin_screen.dart  plans_list_pane.dart  plan_editor_pane.dart
                   plan_editor_controller.dart  activity_tile.dart  add_activity_form.dart
                   media_editor.dart  videos_admin_pane.dart
      assistant/   assistant_screen.dart  chat_controller.dart  message_view.dart
                   plan_preview.dart  conversations_pane.dart
    widgets/
      window_class.dart  adaptive_scaffold.dart  offline_banner.dart  confirm_dialog.dart
      auth_image.dart  async_view.dart   # společné loading/empty/error zobrazení
    router.dart                  # go_router: routy, redirect podle AuthService
    theme.dart                   # ColorScheme + ThemeExtension ApexColors
  test/                          # zrcadlí lib/, + test/fixtures/
```

### 4.3 Závislosti (jen tyto, s důvodem)

Přidávej přes `flutter pub add <balík>`, ať se zapíše aktuální kompatibilní verze. Každou
novou závislost mimo tabulku nejdřív schválí člověk.

| Balík                         | Proč                                                                       | Krok |
| ----------------------------- | -------------------------------------------------------------------------- | ---- |
| `go_router`                   | Routing, auth redirect, deep link `?plan=`, zpět na webu.                  | F3   |
| `http`                        | REST + streamovaná SSE odpověď (`Client.send`).                            | F5   |
| `http_parser`                 | `MediaType` pro multipart upload (importuje se přímo, musí být v pubspec). | F10c |
| `flutter_secure_storage`      | Refresh token na Androidu (na webu se nepoužije).                          | F5   |
| `shared_preferences`          | Uložený trénink, téma, cache plánů, chat model a session ID.               | F5   |
| `wakelock_plus`               | Obrazovka nezhasne během tréninku (`useWakeLock`).                         | F7   |
| `audioplayers`                | Přehrání pípnutí z assetů.                                                 | F7   |
| `video_player`                | Videa v galerii aktivity a v lightboxu.                                    | F7   |
| `youtube_player_iframe`       | Vložený YouTube přehrávač (Android + web).                                 | F8   |
| `url_launcher`                | „Open on YouTube“.                                                         | F8   |
| `intl`                        | Formát datumů (tokeny, konverzace).                                        | F9   |
| `image_picker`                | Výběr z galerie a kamera, foto i video (Android + web).                    | F10c |
| `fetch_client`                | **Jen pokud** spike F11a ukáže, že `BrowserClient` na webu nestreamuje.    | F11  |
| dev: `flutter_lints`          | Výchozí lint z `flutter create`.                                           | F3   |
| dev: `flutter_launcher_icons` | Ikony aplikace z `public/logo512.png` (volitelné).                         | F14  |

Testy používají `package:http/testing.dart` (`MockClient`) a ručně psané fakes. Mockovací
knihovnu nepřidávej.

### 4.4 Responzivita a navigace

- `window_class.dart`: `enum WindowClass { compact, medium, expanded }`,
  `windowClassFor(double width)` s hranicemi `< 600`, `< 840`, jinak expanded. Pro šířku obsahu
  ≥ 1200 omez maximální šířku (`ConstrainedBox(maxWidth: 1080)`, jako CSS `page-wrap`).
- `AdaptiveScaffold`: sdílený seznam `AppDestination(icon, selectedIcon, label, path)`. Compact:
  `Scaffold.bottomNavigationBar = NavigationBar`. Medium: `Row(NavigationRail, Expanded(body))`.
  Expanded: `NavigationRail(extended: true)`. Nikdy obojí najednou. Napojit přes
  `StatefulShellRoute.indexedStack`, aby každá sekce držela svůj stav.
- Kanonické layouty: Workout = jeden sloupec, max 512 dp (jako `max-w-lg`). Admin = list/detail
  (compact: seznam → push editoru, expanded: seznam | editor). Assistant = supporting pane
  (compact: konverzace v bottom sheetu, expanded: chat | konverzace). Videos = feed (1 sloupec,
  od 840 dp grid 2 sloupce).
- Responzivní smoke test (povinný pro každou obrazovku): widget test, který obrazovku vykreslí
  při šířce 360, 600, 840 a 1280 dp a při `textScaler` 1.3 a ověří `tester.takeException() == null`
  (overflow ve Flutteru v testu vyhodí výjimku). Helper `test/helpers/responsive.dart`:

```dart
Future<void> pumpAtWidth(WidgetTester tester, Widget app, double width,
    {double textScale = 1.0}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(size: Size(width, 900),
        textScaler: TextScaler.linear(textScale)),
    child: app));
  await tester.pumpAndSettle();
}
```

### 4.5 Téma

Barvy převezmi z `src/styles.css` (`:root` pro light, blok pro dark, najdi ho v souboru).
Light: `lagoon #0ea5e9`, `lagoon-deep #0284c7`, `sea-ink #0f172a`, `sea-ink-soft #475569`,
`rest #059669`, `learning #9333ea`, `danger #b91c1c`, `success #047857`, pozadí `#f8fafc`.

- `ColorScheme.fromSeed(seedColor: lagoon, brightness: …)` a `copyWith(primary: lagoon,
error: danger, surface: bg-base, onSurface: sea-ink, onSurfaceVariant: sea-ink-soft)`.
- `ThemeExtension<ApexColors>` s `rest`, `learning`, `success`, `line`, `chip`, `inkSoft`
  pro barvy, které `ColorScheme` nemá (typ aktivity, úspěch).
- `ThemeMode` light/dark/system se ukládá pod klíčem `theme` s hodnotami `light`/`dark`/`auto`
  (stejné hodnoty jako web).

### 4.6 Lokální úložiště (klíče)

| Klíč                     | Obsah                                                                                              | Kde                      |
| ------------------------ | -------------------------------------------------------------------------------------------------- | ------------------------ |
| `refresh_token`          | refresh JWT (jen token transport)                                                                  | `flutter_secure_storage` |
| `workout-session-v1`     | JSON `{ planId, activityIndex, isPlaying, isCompleted, endsAt, remaining }` (stejný tvar jako web) | `shared_preferences`     |
| `sound-enabled`          | bool                                                                                               | `shared_preferences`     |
| `theme`                  | `light` / `dark` / `auto`                                                                          | `shared_preferences`     |
| `plans-cache-v1`         | JSON odpovědi `GET /api/v1/plans` pro aktuálního uživatele + `userId`                              | `shared_preferences`     |
| `chat_model`             | ID modelu                                                                                          | `shared_preferences`     |
| `chat_session_<modelId>` | UUID aktivní konverzace pro model                                                                  | `shared_preferences`     |

Při odhlášení smaž `refresh_token`, `plans-cache-v1`, `workout-session-v1` a `chat_session_*`.
`theme` a `sound-enabled` zůstanou.

---

## 5. Krok F0 — Toolchain a otevřená rozhodnutí 👤

**Cíl:** připravené prostředí a rozhodnutí, bez kterých se nedá dokončit F13–F14.

**Postup**

1. Ověř stav: `flutter doctor -v` (WSL). Výchozí stav k 2026-12-06: Flutter 3.44.6 / Dart 3.12.2
   (snap) je, ve WSL chybí Java a Android SDK. Ve Windows je Android SDK
   (`%LOCALAPPDATA%\Android\Sdk`: `platform-tools`, `build-tools`, `platforms`, `emulator`).
2. 👤 Instalace ve WSL (systémová změna, nech potvrdit člověkem):
   ```bash
   apt-get update && apt-get install -y openjdk-17-jdk-headless unzip
   mkdir -p /opt/android-sdk/cmdline-tools && cd /opt/android-sdk/cmdline-tools
   # stáhnout aktuální "commandlinetools-linux-*_latest.zip" z developer.android.com/studio#command-tools
   unzip commandlinetools-linux-*_latest.zip && mv cmdline-tools latest
   export ANDROID_HOME=/opt/android-sdk PATH="$PATH:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools"
   sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0"   # verze podle flutter doctor
   flutter config --android-sdk /opt/android-sdk
   flutter doctor --android-licenses
   ```
   `ANDROID_HOME` a `PATH` přidej do `~/.bashrc`.
3. Instalace na zařízení přes Windows adb: `ADB="/mnt/c/Users/<win-user>/AppData/Local/Android/Sdk/platform-tools/adb.exe"`,
   `"$ADB" devices`, `"$ADB" install -r <apk>`. Fyzický telefon k lokálnímu serveru:
   `"$ADB" reverse tcp:3000 tcp:3000` (pak `API_BASE_URL=http://localhost:3000`). Emulátor
   dosáhne serveru ve WSL přes `http://10.0.2.2:3000` (WSL2 forwarduje localhost do Windows).
4. 👤 Rozhodnutí, která zapiš do §2 jako D15–D17:
   - **D15 applicationId** pro Android. Doporučení `io.github.lenny606.apex`. Po prvním vydání se
     nedá změnit.
   - **D16 produkční doména** pro `env/android-prod.json` (HTTPS). GitHub secret `HOST` je jen
     IP pro SSH.
   - **D17 úložiště upload keystore** mimo repo a jeho záloha (heslo ve správci hesel).

**Hotovo, když:** `flutter doctor` nehlásí chybu u Android toolchainu (Android Studio a Chrome
smí chybět), D15–D17 jsou zapsané.

---

## 6. Backend

### F1 — Request user, auth service a `/api/v1/auth/*`

**Předpoklady:** F0 bod 1. Načti guidance:
`npx @tanstack/intent@latest load @tanstack/start-client-core#start-core/server-routes`.

**Čti:** `src/server/auth.ts`, `src/auth/*.ts`, `src/routes/api.mcp.ts` (vzor server route s bearer),
`src/routes/-api.upload.test.ts` (vzor testu handleru).

**Soubory**

- nový `src/auth/request-user.ts` (§4.1.1)
- nový `src/auth/auth-service.ts`: funkce bez závislosti na request contextu, které berou
  `deps = { db, users, refreshStore }` a vstup a vracejí výsledek nebo vyhazují
  `AuthError(status, code, message)`:
  `registerUser(deps, { email, password })` → `PublicUser`;
  `authenticateUser(deps, { email, password })` → `PublicUser` (dummy hash pro neznámý e-mail);
  `issueTokenPair(deps, user)` → `{ accessToken, accessTokenExpiresAt, refreshToken, refreshTokenExpiresAt, jti }`;
  `rotateRefreshToken(deps, refreshToken)` → `{ user, pair }` (verify → `isActive` → při reuse
  `revokeAllForUser` a 401 → getById → revoke starého jti → nový pár);
  `revokeRefreshToken(deps, refreshToken)` → void (tichý no-op pro neplatný token).
- nový `src/api/v1/http.ts`: `json(data, status = 200)`, `apiError(status, code, message, issues?)`,
  `withUser(request, handler)` (401 s `WWW-Authenticate` podle `isInvalidBearer`, CSRF kontrola pro
  `via === 'cookie'` a metodu ≠ GET), `mapError(error)` (§4.1.3), `readJson(request)`.
- nový `src/api/v1/auth.ts`: handlery `register`, `login`, `refresh`, `logout`, `me`. Cookie
  transport používá `setAuthCookies` / `clearAuthCookies` / `readRefreshCookie` z `src/auth/cookies.ts`
  (fungují i v server route handleru). IP pro rate limit z `getRequestIP()`
  (`@tanstack/react-start/server`).
- nové routy (tenké, jen předají `request` do handleru, vzor `api.mcp.ts`, importy lazy):
  `src/routes/api.v1.auth.register.ts`, `api.v1.auth.login.ts`, `api.v1.auth.refresh.ts`,
  `api.v1.auth.logout.ts`, `api.v1.me.ts`
- testy `src/api/v1/auth.test.ts` (in-memory DB přes `createDb(':memory:')` + `runMigrations`,
  mock `../../db/client#getDb` jako v `-api.upload.test.ts`)
- nový `specs/http/api-v1.http` (sekce Auth)

`src/server/auth.ts` **neměň**. Duplicita s auth-service je vědomý dluh (§12 R7).

**Testy (minimum)**

- register token: 201, vrací pár tokenů, uživatel má klonované výchozí plány; duplicitní e-mail → 409;
  krátké heslo → 400 `validation`.
- login: špatné heslo i neznámý e-mail → 401 se stejnou zprávou; token transport vrací pár.
- refresh: platný → nový pár a starý jti neaktivní; znovu použitý starý → 401 a všechny jti
  uživatele revokované; chybějící token → 401.
- logout: jti revokovaný, další refresh s ním → 401.
- `getRequestUser`: platný bearer → `via: 'bearer'`; expirovaný/nesmyslný bearer → `null` (bez
  fallbacku na cookie, i když mock session vrací uživatele); `tap_…` se jako bearer nebere;
  bez hlavičky → cookie větev.
- `GET /api/v1/me` s bearerem → `{ user }`; bez auth → 401.
- CSRF: cookie POST s cizím `Origin` → 403, bearer POST s cizím `Origin` → projde.

**Ověření:** backend příkazy z §0.2. Ručně: `npm run dev` a sekce Auth v `specs/http/api-v1.http`.

**Hotovo, když:** testy výše projdou, `routeTree.gen.ts` se přegeneroval sám (dev/build), React
login dál funguje (ruční přihlášení na `http://localhost:3000/login`).

### F2 — Datové endpointy `/api/v1` a bearer v existujících endpointech

**Předpoklady:** F1.

**Čti:** `src/server/plans.ts`, `src/server/videos.ts`, `src/server/api-tokens.ts`,
`src/repositories/{sqlite-plan-repository,video-repository,api-token-repository}.ts`.

**Soubory**

- `src/api/v1/plans.ts`, `videos.ts`, `api-tokens.ts`, `chat-models.ts` (handlery podle §4.1.3,
  stejná validace jako server functions, repozitáře přes lazy import jako `server/plans.ts#getRepo`)
- routy: `src/routes/api.v1.plans.ts` (GET, POST), `api.v1.plans.$planId.ts` (GET, PATCH, DELETE),
  `api.v1.plans.reorder.ts` (POST), `api.v1.videos.ts`, `api.v1.videos.$videoId.ts`,
  `api.v1.api-tokens.ts`, `api.v1.api-tokens.$tokenId.ts`, `api.v1.chat.models.ts`
- úprava (jen výměna auth řádku, §4.1.4): `src/routes/api.upload.ts`, `api.generate-image.ts`,
  `uploads.$filename.ts`, `api.chat.ts`, `api.chat.sessions.ts`, `api.chat.sessions.$sessionId.ts`
- testy `src/api/v1/plans.test.ts`, `videos.test.ts`, `api-tokens.test.ts`
- `specs/http/api-v1.http`: sekce Plans, Videos, API tokens, Upload (multipart), Chat sessions

**Testy (minimum)**

- plans: CRUD + reorder; cizí plán → GET 404, PATCH 404, DELETE 404; neplatné tělo → 400 s `issues`;
  PATCH s aktivitami bez `duration` → 120 s (výchozí z `activityInput`).
- videos: neplatná URL → 400; PATCH cizího → 404.
- api-tokens: POST vrací `tap_…`, GET ho neobsahuje v plaintextu, DELETE → token neautentizuje.
- `/uploads/:filename` s bearerem → 200 (nový test vedle `-api.upload.test.ts`, existující testy
  musí projít beze změny).

**Hotovo, když:** všechny testy včetně existujících projdou a React UI funguje (ruční průchod
`/`, `/admin`, `/videos`, `/assistant`, `/settings`).

---

## 7. Flutter základ

### F3 — Kostra projektu, téma, navigace

**Předpoklady:** F0 (Flutter funguje). F1–F2 nejsou potřeba.

**Postup**

1. `flutter create --org <D15 bez posledního segmentu> --project-name apex --platforms=android,web flutter`
   (když D15 ještě není, `--org io.github.lenny606` a zapiš odchylku).
2. Do `.gitignore` v kořeni repa přidej:
   ```text
   /public/app/
   flutter/build/
   flutter/.dart_tool/
   flutter/android/key.properties
   *.jks
   *.keystore
   flutter/env/*.local.json
   ```
3. Závislosti pro tento krok: `go_router`. Vytvoř `env/web.json`, `env/android-dev.json`
   (`android-prod.json` až v F14).
4. `lib/config/env.dart`: `const apiBaseUrl = String.fromEnvironment('API_BASE_URL')`;
   `Uri apiBaseUri()` = prázdné → `Uri.base.origin` (web), jinak `Uri.parse(apiBaseUrl)`.
5. `theme.dart` (§4.5), `widgets/window_class.dart`, `widgets/adaptive_scaffold.dart` (§4.4),
   `router.dart` s `StatefulShellRoute.indexedStack` a 5 placeholder obrazovkami (`Text('Workout')`…),
   `app.dart` s `MaterialApp.router(title: 'Apex', theme, darkTheme, themeMode)`.
6. Android: `android/app/src/main/AndroidManifest.xml` — `android:label="Apex"` a **přidej**
   `<uses-permission android:name="android.permission.INTERNET"/>` (Flutter ho dává jen do debug
   manifestu, release by bez něj neměl síť). Vytvoř `android/app/src/debug/AndroidManifest.xml`
   s `android:usesCleartextTraffic="true"` na `<application>` (HTTP jen pro dev server).
7. Web: `web/index.html` — `<title>Apex</title>`, `<meta name="robots" content="noindex, nofollow">`
   (jako `__root.tsx`), ikony z `public/logo192.png` / `logo512.png` do `web/icons/`.
8. Skript `scripts/build-flutter-web.sh` (spustitelný): `cd flutter && flutter build web --release
--base-href /app/ --dart-define-from-file=env/web.json` (pokud `flutter build web --help` uvádí
   `--pwa-strategy`, přidej `--pwa-strategy=none`, ať se nepere se `sw.js`), potom
   `rm -rf ../public/app && cp -r build/web ../public/app`.

**Testy:** `test/widgets/window_class_test.dart` (hranice 599/600/839/840),
`test/widgets/adaptive_scaffold_test.dart` (360 → `NavigationBar`, 700 → `NavigationRail` bez
labelů, 1000 → `extended`, nikdy obojí) + responzivní smoke test kostry.

**Ověření:** Flutter příkazy, web build, Android debug build. Ruční kontrola webu:
`scripts/build-flutter-web.sh && npm run dev` → `http://localhost:3000/app/index.html` ukáže kostru
s navigací. Zjisti a zapiš do §11, jestli funguje i `http://localhost:3000/app/` (bez `index.html`).

**Hotovo, když:** projde všechno výše a `lib/domain/` zatím neexistuje nebo nic z Flutteru neimportuje.

### F4 — Doména (čistý Dart) s testy parity

**Čti:** `src/domain/plans.ts`, `src/domain/users.ts`, `src/utils/time.ts`, `src/utils/youtube.ts`
(+ `youtube.test.ts`), `src/utils/time.test.ts`, `src/hooks/useWorkoutSession.ts`,
`src/hooks/useAdminState.ts` (parse funkce a `createDefaultPlanData`), `src/routes/_authenticated/admin.tsx#formatTotal`,
`src/components/Chat.tsx#formatDuration`.

**Soubory a obsah**

- `plan.dart`: `ActivityType { exercise, rest, learning }`, `Media`, `Activity`, `TrainingPlan`
  s `fromJson` / `toJson` (volitelná pole se při `null` do JSON nezapisují), `copyWith`,
  `totalDuration`. `user.dart` (`PublicUser`, `Role`), `video.dart`, `api_token.dart`,
  `chat_model_info.dart`.
- `format.dart`: `formatTime(int secs)` (MM:SS, záporné → `00:00`), `formatTotal(List<Activity>)`
  (`"5 min 30 s"`, `"5 min"`, `"45 s"`), `formatDuration(int seconds)` (`"45s"`, `"2min"`, `"2min 5s"`).
- `youtube.dart`: přesný port `parseYouTubeId` (watch, youtu.be, shorts, embed, live, v, music.,
  m., youtube-nocookie, holé 11znakové ID), `youTubeWatchUrl`, `youTubeThumbnailUrl`
  (`https://i.ytimg.com/vi/<id>/hqdefault.jpg`).
- `admin_rules.dart`: `parseDurationField(String)` (neplatné nebo ≤ 0 → 120), `parseSetsField(String)`
  (neplatné nebo ≤ 0 → `null`), `defaultNewPlan()` (stejný obsah jako `createDefaultPlanData`).
- `uuid.dart`: `uuidV4()` z `Random.secure()` (verze a varianta bity nastavené správně).
- `workout_session.dart` (srdce F7):

```dart
class WorkoutState {            // immutable
  final String planId;
  final int activityIndex;
  final int secondsRemaining;
  final bool isPlaying;
  final bool isCompleted;
  final int? endsAtMs;          // epoch ms konce aktuální aktivity, jen když hraje
}
enum WorkoutSound { low, high, complete }
class Transition { final WorkoutState state; final List<WorkoutSound> sounds; }

WorkoutState initialState(TrainingPlan plan);
Transition playPause(WorkoutState s, TrainingPlan plan, int nowMs);
Transition stop(WorkoutState s, TrainingPlan plan);
Transition skipForward(WorkoutState s, TrainingPlan plan, int nowMs);
Transition skipBackward(WorkoutState s, TrainingPlan plan, int nowMs);
Transition tick(WorkoutState s, TrainingPlan plan, int nowMs);
WorkoutState reconcile(PersistedSession p, TrainingPlan plan, int nowMs);
// + PersistedSession.fromJson/toJson ve tvaru webového `workout-session-v1`
```

Sémantika (musí sedět s `useWorkoutSession.ts`; zvuky se vrací v `sounds`, nepřehrávají se):

| Akce                                                       | Výsledek                                                                                                         | Zvuky              |
| ---------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------- | ------------------ |
| `playPause`, plán bez aktivit                              | beze změny                                                                                                       | —                  |
| `playPause`, dokončeno                                     | index 0, zbývá `duration[0]`, `isCompleted=false`, `isPlaying=true`, `endsAt = now + duration[0]*1000`           | `low`              |
| `playPause`, jinak                                         | přepne `isPlaying`; při startu `endsAt = now + secondsRemaining*1000`, při pauze `endsAt = null`                 | `low`              |
| `stop`                                                     | index 0, zbývá `duration[0]`, nehraje, nedokončeno, `endsAt = null`                                              | `low`              |
| `skipForward` na poslední aktivitě                         | `isPlaying=false`, `isCompleted=true`                                                                            | `complete`         |
| `skipForward` jinak                                        | index+1, zbývá `duration[i+1]`, `isCompleted=false`; když hraje, nový `endsAt`                                   | `high`             |
| `skipBackward` na indexu 0                                 | beze změny                                                                                                       | —                  |
| `skipBackward` jinak                                       | index−1, zbývá `duration[i-1]`; když hraje, nový `endsAt`                                                        | `high`             |
| `tick`, nehraje / dokončeno / `endsAt == null`             | beze změny                                                                                                       | —                  |
| `tick`, `remaining = max(0, round((endsAt-now)/1000)) > 0` | `secondsRemaining = remaining`                                                                                   | —                  |
| `tick`, remaining 0 a existuje další aktivita              | index+1, zbývá `duration[i+1]`, `endsAt = now + duration[i+1]*1000`                                              | `high`             |
| `tick`, remaining 0 a poslední aktivita                    | `secondsRemaining=0`, `isPlaying=false`, `isCompleted=true`                                                      | `high`, `complete` |
| `reconcile`                                                | přesný port funkce `reconcile` (dokončené, pozastavené, fast-forward přes uplynulé aktivity, dokončení po konci) | —                  |

**Testy (povinné, `test/domain/*`):** JSON round-trip plánu s médii i bez volitelných polí;
`formatTime` (0, 59, 60, 3599, −1); `formatTotal` a `formatDuration` (hranice 59/60/61); `parseYouTubeId`
převezmi **všechny** případy z `src/utils/youtube.test.ts`; `parseDurationField`/`parseSetsField`
(`""`, `"0"`, `"-5"`, `"abc"`, `"90"`); workout: každý řádek tabulky výše a pro `reconcile` aspoň
pozastavená session, běžící uprostřed aktivity, přeskok přes 2 aktivity a doběhnutí za konec
(plán z `DEFAULT_PLANS[0]`, pevné `nowMs`). Test, který ověří, že žádný soubor v `lib/domain/`
neobsahuje `package:flutter`.

**Hotovo, když:** Flutter příkazy projdou a domain testy pokrývají celou tabulku.

### F5 — Datová vrstva: ApiClient, tokeny, AuthService

**Předpoklady:** F1, F2, F4. Závislosti: `http`, `flutter_secure_storage`, `shared_preferences`.

**`ApiClient`** (`data/api_client.dart`)

- Konstruktor: `ApiClient({required Uri baseUri, required http.Client client, required TokenProvider tokens})`.
- `Future<Map<String, dynamic>> getJson(String path)`, `postJson`, `patchJson`, `delete`,
  `Future<http.StreamedResponse> send(http.BaseRequest)` (pro SSE a multipart).
- Timeout 15 s na JSON (`.timeout(const Duration(seconds: 15))`), 60 s na upload a generování
  obrázku. U SSE timeout jen na příchod hlaviček.
- Bearer hlavičku přidá jen v token transportu (`!kIsWeb`). Při 401 s
  `WWW-Authenticate: Bearer error="invalid_token"` jednou zavolá `tokens.refresh()` (single-flight:
  souběžné požadavky čekají na **jeden** `Future`, jinak server detekuje reuse a zruší session)
  a požadavek zopakuje. Druhý 401 → `AuthExpiredException` → AuthService odhlásí.
- Chyby převádí na `ApiException(statusCode, code, message, issues)` z těla `{ error: … }`
  (nebo z plain textu u starých endpointů). `SocketException` / `http.ClientException` /
  `TimeoutException` → `NetworkException` a `ConnectivityState.markOffline()`. Úspěch →
  `markOnline()`.
- Neloguje hlavičky, tokeny ani těla (`debugPrint` jen metoda + path + status v debug módu).

**`TokenStore`** (`data/token_store.dart`): `readRefreshToken`, `writeRefreshToken`, `clear`.
`SecureTokenStore` (Android, `flutter_secure_storage`), `NoopTokenStore` (web, cookies řeší prohlížeč).

**`AuthService extends ChangeNotifier`** (`data/auth_service.dart`)

- Stav: `AuthStatus { unknown, signedOut, signedIn }`, `PublicUser? user`, access token
  a jeho expirace v paměti.
- `bootstrap()`: token režim → je-li refresh token, `POST /auth/refresh`, jinak signedOut.
  Cookie režim → `GET /api/v1/me` (200 → signedIn, 401 → signedOut).
- `login(email, password)`, `register(...)`: `transport` = `kIsWeb ? 'cookie' : 'token'`.
- `refresh()` single-flight; `logout()` volá `/auth/logout` (chybu ignoruje), maže úložiště
  podle §4.6 a nastaví signedOut.
- `mediaHeaders()` → `{'Authorization': 'Bearer …'}` v token režimu, `{}` na webu.

**API služby** `plans_api.dart`, `videos_api.dart`, `api_tokens_api.dart`, `chat_api.dart`
(zatím jen `listSessions`, `deleteSession`, `getMessages`, `listModels`), `media_api.dart`
(až v F10c): tenké, typované funkce nad `ApiClient` → doménové modely.

**Testy:** `MockClient`: úspěch, 401 → refresh → retry → úspěch; 401 → refresh selže →
`AuthExpiredException`; **dva souběžné** požadavky s 401 → refresh zavolán jednou; timeout →
`NetworkException` a offline; 404 → `ApiException(code: not_found)`; 500 s plain textem;
poškozený JSON. AuthService: bootstrap s/bez refresh tokenu, logout maže klíče.

**Hotovo, když:** testy projdou a žádný soubor v `data/` neimportuje `features/`.

### F6 — Přihlášení, registrace, guard

**Čti:** `src/components/auth/AuthForm.tsx`, `src/routes/login.tsx`, `register.tsx`, `_authenticated.tsx`.

- `go_router` `redirect`: `status == unknown` → splash (`CircularProgressIndicator`);
  signedOut a cesta ≠ `/login`, `/register` → `/login?redirect=<původní cesta>`; signedIn na
  `/login` nebo `/register` → `/` (nebo `redirect`). `refreshListenable: authService`.
- `AuthForm`: e-mail (`TextInputType.emailAddress`, autofill), heslo s přepínačem viditelnosti
  (parita s `3b9640f`), validace (e-mail, heslo ≥ 8 u registrace), tlačítko disabled během
  odesílání, chybová hláška ze serveru (`ApiException.message`), max šířka 420 dp, vystředěno.
  Odkazy „No account yet? Create one“ a opačně.
- Odhlášení: v Settings (F9) a v `NavigationRail.trailing` na medium a expanded.

**Testy:** widget testy formuláře (validace, disabled stav, zobrazení chyby), redirect logika
(fake AuthService), responzivní smoke test login obrazovky.

**Hotovo, když:** na webu (`/app/index.html`) i na Androidu (emulátor + `android-dev.json`)
jde zaregistrovat, odhlásit a přihlásit, po restartu aplikace zůstává uživatel přihlášený
(Android: refresh token; web: cookie).

---

## 8. Featury

### F7 — Workout (timer)

**Čti:** `src/routes/_authenticated/index.tsx`, `src/components/workout/*.tsx` (všech 7),
`src/hooks/useWakeLock.ts`, `src/utils/audio.ts`.

**Závislosti:** `wakelock_plus`, `audioplayers`, `video_player`.

1. `tool/gen_beeps.dart`: zapíše 16bit PCM mono 44,1 kHz WAV do `assets/sounds/`:
   `beep_low.wav` (880 Hz, 0,35 s), `beep_high.wav` (1200 Hz, 0,35 s): sinus, gain 0,12
   s exponenciálním poklesem na 0,01 za 0,3 s. `complete.wav`: tóny 987,77 / 1046,5 / 1318,51 Hz
   v čase 0 / 0,2 / 0,4 s, každý 0,18 s, gain 0,1 → 0,005 za 0,15 s. Spusť `dart run tool/gen_beeps.dart`,
   WAV soubory commitni a zaregistruj v `pubspec.yaml`.
2. `SoundPlayer`: `play(WorkoutSound)`, nic nedělá, když je zvuk vypnutý. Chyby přehrání tiše ignoruje.
3. `WorkoutController extends ChangeNotifier` (`features/workout/workout_controller.dart`):
   drží `plans`, `selectedPlanId`, `WorkoutState`, `soundEnabled`. Metody volají čisté přechody
   z F4 a předávají `sounds` do `SoundPlayer`. `Timer.periodic(250 ms)` běží jen při `isPlaying`.
   Po každé změně stav uloží (`workout-session-v1`). Wakelock zapne, když hraje a není dokončeno,
   jinak ho vypne. Implementuje `WidgetsBindingObserver`: při `resumed` udělá `reconcile`
   s `DateTime.now()`. Při startu aplikace načte uloženou session a vybere její plán, pokud
   existuje. Explicitní `?plan=` má přednost (stejně jako web). Změna plánu = reset (bez zvuku).
   Čas bere z injektovaného `int Function() nowMs` kvůli testům.
4. UI `WorkoutScreen` (jeden sloupec, max 512 dp): kruhový průběh aktivity (`CustomPainter`,
   poloměr a výpočet z `ProgressCircle.tsx`/`getTimerMetrics`), velký čas `formatTime`
   s `FontFeature.tabularFigures()`, typ aktivity barvou (`exercise` primary, `rest` ApexColors.rest,
   `learning` ApexColors.learning), `CurrentActivityInfo` (sets/reps/weight jako chips, popis u
   learning, obrazovka „Session complete“), ovládání (zpět, play/pause, stop, vpřed, zvuk), průběh
   tréninku (`WorkoutProgress.tsx`), karta další aktivity, výběr plánu, prázdný stav „No activities
   yet“ s tlačítkem do Adminu. Všechna tlačítka ≥ 48 dp se `Semantics`/`tooltip` podle `aria-label`
   z Reactu. Mezerník: `CallbackShortcuts` (`LogicalKeyboardKey.space` → playPause) s `Focus(autofocus)`,
   nesmí se spustit v textovém poli.
5. Média: `AuthImage` (`widgets/auth_image.dart`, `Image.network(url, headers: auth.mediaHeaders())`
   s `errorBuilder`), náhledy 112×80 v horizontálním seznamu, video náhled se statickým prvním
   snímkem (`VideoPlayerController.networkUrl(uri, httpHeaders: …)`, bez autoplay v seznamu kvůli
   výkonu a datům, odchylka od webu). Lightbox jako `showDialog`/fullscreen route: předchozí/další,
   zavřít, název souboru, video s ovládáním. URL: `<apiBase>/uploads/<fileName>`.
6. Data: `PlansApi.list()` přes `FutureBuilder`/stav v controlleru, `AsyncView` pro loading/error/empty.
7. Deep link: `/?plan=<id>` vybere plán, pokud existuje.

**Testy:** controller s falešným časem a falešným `SoundPlayer` (start → 3 tiky → přechod aktivity
→ pípnutí `high`; doběhnutí → `complete`; persist → nový controller → reconcile), widget testy
(play/pause mění ikonu, prázdný plán ukáže prázdný stav, dokončení ukáže „Session complete“),
responzivní smoke test 360/600/840/1280 + text scale 1.3.

**Hotovo, když:** na Androidu i webu proběhne celý plán „HIIT & Endurance Cardio“ (zkrať si
trvání přes Admin na webu), pípnutí hrají, obrazovka nezhasne, po zabití aplikace uprostřed
aktivity a znovuotevření timer pokračuje se správným zbývajícím časem.

### F8 — Videa

**Čti:** `src/routes/_authenticated/videos.tsx`, `src/components/YouTubeEmbed.tsx`.
**Závislosti:** `youtube_player_iframe`, `url_launcher`.

- Nadpis „Videos“ + počet (`1 video` / `N videos`), prázdný stav s odkazem do Adminu.
- Karta: náhled `youTubeThumbnailUrl` s tlačítkem Play (≥ 48 dp). Po kliknutí
  `YoutubePlayer` (mute na start, fullscreen povolen), pod tím název a „YouTube“
  (`url_launcher`, `LaunchMode.externalApplication`).
- Compact: 1 sloupec. Expanded: grid 2 sloupce (`SliverGrid`, `childAspectRatio` podle 16:9 + text).
- V jednom okamžiku hraje nejvýš jedno video (při startu dalšího předchozí zavři).

**Testy:** prázdný stav, počet, responzivní smoke test (přehrávač v testu nahraď náhledem: player
se vytváří až po kliknutí).

**Hotovo, když:** video se přehraje na Androidu i na webu a „YouTube“ otevře aplikaci nebo prohlížeč.

### F9 — Nastavení (API tokeny, téma, odhlášení)

**Čti:** `src/routes/_authenticated/settings.tsx`, `src/components/ThemeToggle.tsx`.
**Závislosti:** `intl`.

- Sekce „API tokens“: formulář jméno (výchozí `Claude Code`, max 64) + „Create token“;
  po vytvoření box „Copy now — shown only once.“ s příkazem
  `claude mcp add --transport http training <origin>/api/mcp --header "Authorization: Bearer <token>"`,
  kde `<origin>` = `apiBaseUri().origin`. Tlačítko Copy (`Clipboard.setData`, stav „Copied“ 2 s).
- Seznam tokenů: název, „created <datum> · last used <datum/čas | never>“, revoke s potvrzovacím
  dialogem „Revoke “<name>”?“. Prázdný stav „No active tokens.“
- Sekce „Appearance“: `SegmentedButton` Light / Dark / Auto (klíč `theme`).
- Sekce „Account“: e-mail uživatele, „Sign out“.

**Testy:** vytvoření tokenu zobrazí příkaz s tokenem, revoke volá API po potvrzení, přepnutí tématu
uloží hodnotu, responzivní smoke test.

### F10 — Administrace

Rozdělená na 4 commity (F10a–F10d). Obrazovka `AdminScreen` má `TabBar`: **Plans** | **Videos**.

**F10a — Seznam plánů.** Čti `PlansSidebar.tsx`, `useAdminState.ts#usePlansList`. Seznam s výběrem,
„New“ (vytvoří `defaultNewPlan()` přes POST, vybere ho), smazání s dialogem „Are you sure you want to
delete this entire training plan?“, řazení `ReorderableListView` + šipky nahoru a dolů jako
přístupnostní záloha. Reorder je optimistický (`POST /plans/reorder`), při chybě znovu načte seznam.
Compact: seznam je celá obrazovka a tap otevře editor jako novou routu `/admin/plans/:id`.
Expanded: dvě panely (seznam 320 dp | editor), výběr drž ve stavu, při přechodu compact ↔ expanded
se neztratí.

**F10b — Editor plánu.** Čti `PlanEditorHeader.tsx`, `PlanMetaForm.tsx`, `ActivitiesList.tsx`,
`ActivityItem.tsx`, `AddActivityForm.tsx`, `EmptyPlanEditorState.tsx`, `useAdminState.ts`.
`PlanEditorController extends ChangeNotifier`: hluboká kopie vybraného plánu jako draft,
`hasUnsavedChanges`, `updateMeta`, `updateActivity(index, field, value)` (duration/sets přes
`admin_rules`), `reorderActivity`, `moveActivity`, `deleteActivity` (s potvrzením), `addActivity`,
`save()` (`PATCH` s celým draftem bez `id`, pak reload, banner „Saved“ na 3 s), `discard()`
(s potvrzením). Hlavička: název, „Activities · N · <formatTotal>“, Save (disabled bez změn), Discard.
Meta formulář: název (povinný), popis, dny v týdnu 1–7. Aktivita: název, typ, trvání (s), sets,
reps, weight, popis; u typu `rest` se sets/reps/weight skryjí (ověř podle `ActivityItem.tsx`).
Přidání: formulář s disabled tlačítkem při prázdném názvu (parita s `5963b8c`). Neuložené změny:
`PopScope` + dialog při odchodu z editoru, při změně výběru plánu i při přepnutí tabu nebo sekce.

**F10c — Média aktivity.** Čti `MediaUpload.tsx`. Závislosti `image_picker`, `http_parser`.
`MediaApi.upload(XFile)` (multipart pole `file`, `filename`, `contentType` z `mimeType` nebo přípony,
klient odmítne > 50 MB a jiné než image/video se stejnou hláškou jako web), `MediaApi.generateImage(name, description)`.
Tlačítka: „Upload“ (`pickMultipleMedia`), „Take photo“ (`ImageSource.camera`), „Record video“
(`pickVideo(source: camera)`), „Generate with AI“ (disabled bez názvu aktivity, indikátor průběhu,
timeout 60 s). Náhledy s odebráním. Média se k aktivitě připojí až uložením plánu (jako web).
Na webu se tlačítka kamery skryjí, pokud `ImagePicker().supportsImageSource(ImageSource.camera)`
vrátí false.

**F10d — Správa videí.** Čti `VideosAdmin.tsx`. Přidání (URL + název, chyba „neplatná YouTube URL“
ze serveru), úprava, smazání s potvrzením, náhled s miniaturou.

**Testy (každý podkrok):** controller testy (dirty stav, save posílá správné tělo, discard vrací
originál, parse pravidla), widget testy klíčových interakcí, responzivní smoke test 360/600/840/1280.

**Hotovo, když:** na obou platformách jde vytvořit plán, přidat 3 aktivity, změnit jejich pořadí,
nahrát fotku z galerie i z kamery (Android), vygenerovat AI obrázek, uložit a výsledek se objeví
v React webu (`/admin`) i ve Flutter timeru.

### F11 — AI asistent

Nejsložitější část. Rozdělená na F11a (spike, bez UI) a F11b (implementace).

**F11a — Protokol a fixtures 👤 (stojí peníze za API volání)**

1. Přečti `node_modules/@tanstack/ai-client/dist/esm/chat-client.js` (`sendMessage`,
   `addToolApprovalResponse` kolem ř. 881), `connection-adapters.js` (`fetchServerSentEvents`:
   tvar POST těla a parsování SSE), `node_modules/@tanstack/ai/dist/esm/activities/chat/stream/processor.js`
   a `message-updaters.js` (jak události skládají `UIMessage.parts`).
2. 👤 S člověkem: lokálně `npm run dev` s `OPENAI_API_KEY` v `.env`, model `gpt-4o-mini`.
   Nahraj přes React UI s otevřenými DevTools (Network → `/api/chat` → request payload a
   EventStream) nebo přes `curl -N` s bearer tokenem tyto scénáře:
   (1) prostá odpověď, (2) tool call bez approval (`list_plans`), (3) `create_plan` → approval-requested,
   (4) pokračování po Approve, (5) po Deny, (6) `start_workout`, (7) chyba (neplatný model nebo
   vypnutý klíč → `RUN_ERROR`), (8) přerušení (Stop).
3. Ulož do `flutter/test/fixtures/agui/<nn>-<scenario>.request.json` (tělo POST)
   a `<nn>-<scenario>.sse` (surová odpověď). Z fixtures odstraň e-maily a tokeny.
4. Sepiš `specs/flutter-agui-protocol.md`: tvar POST těla (`messages`, `forwardedProps.model`,
   `forwardedProps.sessionId`, další pole, která klient posílá), seznam událostí, které server
   opravdu posílá, a mapování událost → změna `UIMessage` (text, thinking/reasoning, tool-call
   stavy `input-streaming` / `input-complete` / `approval-requested` / `complete` / `error`,
   `approval.id`), jak se posílá odpověď na approval a co je `GET /api/chat` (persistované parts).
5. Ověř streamování na Flutter webu: malá testovací obrazovka nebo integrační test, který
   z `/app/` pošle požadavek (scénář 1) a měří, jestli `TEXT_MESSAGE_CONTENT` chodí průběžně.
   Když `package:http` `BrowserClient` doručí všechno najednou, přidej `fetch_client` a zapiš
   to do §11.

**Hotovo, když:** existují fixtures pro všech 8 scénářů a protokolový dokument. Bez toho F11b nezačínej.

**F11b — Implementace**

- `domain/chat/sse_parser.dart`: `Stream<List<int>>` → `Stream<SseEvent>` (řádky `data:`,
  vícenásobné `data`, prázdný řádek ukončuje událost, `\r\n`, komentáře `:`).
- `domain/chat/agui_event.dart`: typované události podle protokolového dokumentu, neznámé typy
  se ignorují (dopředná kompatibilita).
- `domain/chat/agui_reducer.dart`: čistá funkce `List<UiMessage> reduce(List<UiMessage>, AguiEvent)`.
- `domain/chat/ui_message.dart`: `UiMessage { id, role, parts }`, parts `TextPart`, `ThinkingPart`,
  `ToolCallPart { id, name, arguments, state, approval?, output? }` + `toJson`/`fromJson` ve tvaru,
  který čeká server a který vrací `GET /api/chat`.
- `ChatController extends ChangeNotifier`: model a session ID (`chat_model`, `chat_session_<model>`,
  nové ID přes `uuidV4()`), hydratace `GET /api/chat?sessionId=` (odeslání je blokované, dokud
  hydratace neskončí), `send(text)`, `stop()` (zruší subscription a zavře klienta), `respondToApproval(id, approved)`,
  `newConversation()`, seznam konverzací (obnova po dokončení tahu), smazání konverzace s potvrzením.
  `start_workout` v `complete` s `output.ok` → `context.go('/?plan=<planId>')` jen jednou na tool
  call. Tool calls obnovené hydratací se nespouští znovu (parita se `startedRef`).
- UI: výběr modelu (`GET /api/v1/chat/models`), zprávy (uživatel vpravo, asistent vlevo, max 85 %
  šířky), „Thought process“ jako `ExpansionTile`, tool call karta se stavem (texty z `toolLabel`),
  approval s tlačítky Approve/Deny, `PlanPreview` pro `create_plan` (port z `Chat.tsx`, fallback
  na surové argumenty), prázdný stav s příklady, „Loading conversation…“, chyba (`role=alert`),
  vstup: Enter = odeslat, Shift+Enter = nový řádek (web), tlačítka New conversation / Stop / Send.
  Compact: konverzace v bottom sheetu z app baru. Expanded: panel vpravo 240 dp.

**Testy:** parser (fragmentované chunky, `\r\n`, víc událostí v jednom chunku), reducer na každé
fixture → očekávaný stav zpráv (`test/fixtures/agui/<nn>.expected.json`; vygeneruj ho jednou
a ručně zkontroluj proti tomu, co ukázal React UI). Controller: blokace odeslání při hydrataci,
start_workout navigace jen jednou, approval posílá správné tělo (porovnej s fixture 4/5).
Responzivní smoke test.

**Hotovo, když:** na Androidu i webu proběhnou scénáře 1–8 živě a konverzace založená ve Flutteru
je vidět v React UI a naopak.

### F12 — Offline, přístupnost, dotažení

- `plans-cache-v1`: `PlansApi.list()` po úspěchu uloží odpověď. Při `NetworkException` vrátí cache
  (jen pro stejné `userId`) a `ConnectivityState` přepne na offline. `OfflineBanner` nad obsahem:
  „You're offline — cached plans and the workout timer still work.“ Zápisy (admin, chat) offline
  ukážou chybu, nic se nefrontuje.
- Volitelně fonty Inter (text) a Outfit (nadpisy) jako assety (licence OFL, soubory z oficiálních
  repozitářů, licenci přilož do `assets/fonts/`).
- Přístupnost: `Semantics` labely pro všechna icon-only tlačítka (vezmi `aria-label` z Reactu),
  tab traversal na webu, `MediaQuery.disableAnimations` respektovat jako `usePrefersReducedMotion`.
- Projdi checklist „Feature Test Checklist“ ze skillu (`references/flutter-security-testing.md`)
  pro každou featuru a výsledek zapiš do §11 (tabulka featura × stav).

**Hotovo, když:** v režimu letadlo jde na Androidu spustit trénink z cache a responzivní smoke testy
všech obrazovek projdou i s text scale 1.3.

---

## 9. Doručení

### F13 — Flutter web na `/app/` 👤 (mění produkční pipeline)

1. Lokálně: `scripts/build-flutter-web.sh && npm run build && PORT=3100 node --env-file=.env .output/server/index.mjs`
   → `http://localhost:3100/app/index.html`: login (cookie), workout, admin, chat. Ověř, že
   `sw.js` (scope `/`) nerozbije načítání `/app/` (network-first navigace) a že po novém buildu
   se nenačte stará verze (hard reload, pak běžný reload).
2. Úprava `.github/workflows/deploy.yml` před `npm run build`: `subosito/flutter-action@v2`
   (`flutter-version: 3.44.6`, `channel: stable`, `cache: true`), `cd flutter && flutter pub get &&
flutter analyze && flutter test`, `./scripts/build-flutter-web.sh`. Artefakt `.output` pak
   obsahuje `public/app` (ověř v kroku „Bundle release artifact“).
3. 👤 Merge do `main` a nasazení jen s člověkem. Po nasazení ruční smoke test na produkci
   (`https://<doména>/app/index.html`) a zápis do §11.

**Hotovo, když:** produkční `/app/` funguje vedle React webu a CI pipeline je zelená.

### F14 — Android release 👤

1. applicationId z D15 (`android/app/build.gradle.kts` `applicationId` + `namespace`), `versionName`/
   `versionCode` z `pubspec.yaml` (`version: 1.0.0+1`), ikony (`flutter_launcher_icons` z
   `public/logo512.png`, nebo ručně), název „Apex“.
2. 👤 Keystore (`keytool -genkey -v -keystore <D17>/apex-upload.jks -storetype JKS -keyalg RSA
-keysize 2048 -validity 10000 -alias upload`), `android/key.properties` (gitignored) a signing
   config v **Kotlin DSL** (`build.gradle.kts`, ne Groovy ukázka ze skillu). Release: `isMinifyEnabled = true`,
   `isShrinkResources = true`. Ověř, že release build bez R8 chyb běží (pluginy `video_player`,
   `audioplayers`, `flutter_secure_storage`).
3. `env/android-prod.json` (D16, jen HTTPS).
4. Build: `flutter build apk --release --split-per-abi --dart-define-from-file=env/android-prod.json`
   a `flutter build appbundle --release --dart-define-from-file=env/android-prod.json`.
   Artefakty: `build/app/outputs/flutter-apk/`, `build/app/outputs/bundle/release/app-release.aab`.
5. Instalace na telefon, čistá instalace i upgrade přes starší build, smoke test všech featur
   proti produkci.
6. Bezpečnostní report podle šablony skillu do `specs/flutter-release-report.md` (BLOCKER /
   WARNING / INFO, testy, residual risk). Minimálně ověř: `rg -n "api[_-]?key|secret|password|BEGIN PRIVATE|sk_" flutter/lib flutter/env`
   je čistý; release manifest nemá cleartext; v `AndroidManifest.xml` nejsou zbytečná oprávnění;
   tokeny nejsou v logu; keystore je zálohovaný.

**Hotovo, když:** podepsaný APK je nainstalovaný na reálném telefonu, AAB existuje, report nemá BLOCKER.

### F15 — Cutover (jen checklist, provádí se na pokyn člověka) 👤

- [ ] Parita v §11 je kompletní a Flutter web běžel na `/app/` aspoň týden bez chyb.
- [ ] Rozhodnuto, jestli Flutter web převezme `/` (pak `--base-href /`, přesměrování starých URL
      `/admin` → `/#/admin`, úprava `sw.js` nebo jeho odregistrování).
- [ ] React UI (`src/routes/_authenticated/**`, `src/components/**`, `login.tsx`, `register.tsx`,
      server functions) se maže až v samostatném PR. Server routes `/api/**` a `/uploads/**` zůstávají.
- [ ] `specs/PROGRESS.md` a README aktualizované.

---

## 10. Pracovní postup pro jeden krok (šablona)

1. `git status` musí být čistý. Jsi na `feat/flutter-migration`.
2. Přečti v tomto souboru §0–§4 a svůj krok, potom soubory ze „Čti“.
3. Implementuj v pořadí: modely → logika → API → stav → UI.
4. Napiš testy uvedené v kroku, spusť ověření z §0.2, oprav, opakuj.
5. Aktualizuj §11 (checkbox, odchylky) a `specs/PROGRESS.md`.
6. `git add` jen soubory kroku a commit `feat(flutter): F<n> …`.
7. Výstup pro člověka podle Output Contract skillu: co je hotové, změněné soubory, spuštěné
   příkazy a výsledky, responzivní rozhodnutí, bezpečnostní poznámky, co zbývá.

---

## 11. Tracker

- [ ] F0 Toolchain a rozhodnutí D15–D17 👤
- [x] F1 Auth service + `/api/v1/auth/*` + `getRequestUser`
- [x] F2 Datové `/api/v1/*` + bearer v existujících endpointech
- [x] F3 Flutter kostra, téma, navigace, build skript
- [x] F4 Doména + testy parity
- [x] F5 ApiClient, TokenStore, AuthService
- [x] F6 Login, registrace, guard (ruční test na Androidu a v prohlížeči čeká na člověka)
- [x] F7 Workout timer (ruční test na Androidu a v prohlížeči čeká na člověka)
- [x] F8 Videa (ruční test na Androidu a v prohlížeči čeká na člověka)
- [x] F9 Nastavení (ruční test na Androidu a v prohlížeči čeká na člověka)
- [x] F10a Admin – seznam plánů
- [x] F10b Admin – editor plánu
- [x] F10c Admin – média
- [x] F10d Admin – videa (ruční test na Androidu a v prohlížeči čeká na člověka)
- [ ] F11a Chat – protokol a fixtures 👤
- [ ] F11b Chat – implementace
- [ ] F12 Offline, přístupnost, dotažení
- [ ] F13 Flutter web na `/app/` 👤
- [ ] F14 Android release 👤
- [ ] F15 Cutover 👤

**Parita a ověření featur** (vyplňuje se v F12–F14)

| Featura   | Android | Web | Feature Test Checklist | Poznámka |
| --------- | ------- | --- | ---------------------- | -------- |
| Auth      |         |     |                        |          |
| Workout   |         |     |                        |          |
| Videos    |         |     |                        |          |
| Settings  |         |     |                        |          |
| Admin     |         |     |                        |          |
| Assistant |         |     |                        |          |
| Offline   |         |     |                        |          |

**Odchylky od plánu**

- F1: testy `getRequestUser` jsou v samostatném `src/auth/request-user.test.ts` (ne v `auth.test.ts`); CSRF testy jsou v `src/api/v1/auth.test.ts`.
- F1: `src/api/v1/http.ts` navíc exportuje `ApiError`, `safely(run)` a `requireSameOrigin(request)`; `mapError` zná i `AuthError` a `ApiError`.
- F1: hlavička `Authorization: Bearer tap_…` se ignoruje (jako by chyběla), takže request padá do cookie větve; `isInvalidBearer` je pro ni `false`.
- F1: cookie transport kontroluje `Origin` i u `register`, `login`, `refresh` a `logout` (u tokenového transportu ne). Logout bez `refreshToken` v těle se bere jako cookie režim.
- F1: ruční kontrola React loginu v prohlížeči neproběhla (bez prohlížeče); `src/server/auth.ts` ani React UI se nezměnily. Smoke test přes curl prošel (token i cookie transport, reuse = 401).
- F2: handlery `/api/v1` jsou ve `src/api/v1/{plans,videos,api-tokens,chat-models}.ts`, pomocné funkce pro testy v `src/api/v1/test-helpers.ts` (není testovací soubor).
- F2: `DELETE /api/v1/plans/:planId` nejdřív ověří vlastnictví přes `getById`, protože `repo.remove` neznámé id tiše ignoruje; cizí nebo neexistující plán dá 404.
- F2: `DELETE /api/v1/videos/:videoId` a `DELETE /api/v1/api-tokens/:tokenId` vrací vždy 200 `{ id }` (repozitáře neexistující záznam ignorují, plán u nich 404 nepožaduje).
- F2: test bearer přístupu k `/uploads/:filename` je `src/routes/-uploads.test.ts` (včetně Range a 401 pro neplatný bearer).
- F2: ruční průchod React UI (`/`, `/admin`, `/videos`, `/assistant`, `/settings`) neproběhl (bez prohlížeče); pokrývají ho nezměněné existující testy a cookie smoke test přes curl. `src/routeTree.gen.ts` přegenerován `npm run generate-routes`.
- F2: ve vývojovém serveru (Vite) se existující soubory z `uploads/` servírují staticky bez auth, takže curl na `/uploads/<soubor>` tam vrací 200 i bez tokenu. Produkční build (`node .output/server/index.mjs`, nutný `JWT_SECRET`) to ověřil správně: bearer 200, bez tokenu a s neplatným bearerem 401. Bylo tak i před F2.
- F3: `flutter create` s fallbackem `--org io.github.lenny606` (D15 ještě není), applicationId je tedy `io.github.lenny606.apex`; po rozhodnutí D15 ho přepsat.
- F3: Android debug build (`flutter build apk --debug`) neproběhl, ve WSL zatím chybí JDK a Android SDK (F0). Manifesty (INTERNET v main, cleartext jen v debug) jsou upravené, ale neověřené buildem.
- F3: `flutter build web` v téhle verzi (3.44) nezná `--pwa-strategy`, takže skript přepínač přidá jen tehdy, když ho `--help` uvádí. Build i tak vyrobí `flutter_service_worker.js`, což je jen stub, který se sám odregistruje; s `public/sw.js` (scope `/`) se nepere.
- F3: `npm run lint` lintoval i `public/app/` a `flutter/` (desítky tisíc chyb z `main.dart.js`), proto jsou obě cesty v `ignores` v `eslint.config.js`.
- F3: R4 ověřeno na Vite dev serveru (`npm run dev`, :3000): `/app/index.html` 200 text/html, `/app/main.dart.js` 200 text/javascript, `/app/` 200 text/html (vrací Flutter `index.html`, directory index funguje), `/app` bez lomítka také 200. Produkční Nitro build (`.output`) se neověřoval, to patří do F13.
- F3: medium rail je bez labelů (`NavigationRailLabelType.none`) podle tracker řádku testů; popisky zůstávají v sémantice destinací. Pro ikony 5 cílů to může být málo čitelné, případně přepnout na `selected`.
- F3: `AdaptiveScaffold` přijímá `currentIndex`, `onSelected` a `body` (ne `StatefulNavigationShell`), aby šel testovat bez routeru; napojení je v `router.dart`. Přidán i pomocný `ContentWidth` (max 1080 dp) v `window_class.dart`, zatím nepoužitý.
- F3: ikony `web/icons/Icon-*.png` (včetně maskable) i `web/favicon.png` jsou kopie `public/logo192.png` / `logo512.png`; maskable varianta nemá safe zone. Ručně v prohlížeči se kostra nekontrolovala (jen HTTP kódy a widget testy).
- F4: `defaultNewPlan()` vrací `Map<String, dynamic>` (tělo pro `POST /api/v1/plans`: bez id plánu, aktivity s ID `act-<uuid>`), ne `TrainingPlan`, protože plán před založením nemá id.
- F4: `ApiTokenSummary.toJson` zapisuje `lastUsedAt: null` explicitně (v kontraktu je nullable, ne volitelné); `PersistedSession.toJson` stejně zapisuje `endsAt: null` jako web.
- F4: `Activity.copyWith` u volitelných polí (`sets`, `reps`, `weight`, `description`, `media`) rozliší "ponechat" a "nastavit na null" (sentinel), editor admina tak půjde pole vyprázdnit.
- F4: přidáno mimo výčet plánu: `PersistedSession.fromState` (uložení stavu ve tvaru webu), `==`/`hashCode` u `WorkoutState`, `defaultActivityDuration` v `admin_rules.dart`. `parseDurationField`/`parseSetsField` věrně portují `parseInt` (ořez úvodních mezer, číselný prefix, `0x`), takže `"30s"` dá 30 a `"1.9"` dá 1.
- F4: tabulka přechodů v plánu sedí s `useWorkoutSession.ts`, rozdíl nenalezen. Doplněné okrajové chování (plán neurčuje): `skipForward` na poslední aktivitě ponechá `secondsRemaining` (jako web) a vynuluje `endsAtMs`; `skipForward` v plánu bez aktivit dokončí (jako web); `skipBackward` z dokončeného stavu dokončení zruší, ale nespustí hodiny.
- F5: `ApiClient.send` bere místo hotového requestu továrnu `http.BaseRequest Function()`, protože odeslaný request (SSE, multipart) nejde po refreshi znovu poslat; `postJson` má `body` jako pojmenovaný parametr a všechny metody `authenticated` (auth endpointy a `/me` při bootstrapu běží s `authenticated: false`, jinak by 401 z přihlášení vypadalo jako vypršená session).
- F5: `ApiClient` má rozhraní `TokenProvider` (`accessToken`, `refresh()`, `handleAuthExpired()`), které implementuje `AuthService`; cyklus klient ↔ služba se řeší `LazyTokenProvider`. Při `AuthExpiredException` klient zavolá `handleAuthExpired()`, což odhlásí a smaže úložiště.
- F5: refresh se spouští u každého 401 v token režimu, kde byl poslán bearer a odpověď nemá `WWW-Authenticate` nebo v něm je `invalid_token`. Starší routy (`/api/chat*`, `/api/upload`, `/uploads/*`, `/api/generate-image`) totiž vracejí 401 jako plain text bez hlavičky, a podle plánu by se u nich token nikdy neobnovil. Pokud mezitím někdo token už obnovil (`accessToken` se liší od poslaného), klient jen zopakuje požadavek bez dalšího refreshe. V cookie režimu se 401 nerefreshuje (server obnovuje cookies sám), rovnou je `AuthExpiredException`.
- F5: `markOnline()` se volá při jakékoli přijaté odpovědi serveru (i 4xx/5xx), ne jen u úspěchu, protože i chybová odpověď dokazuje dosažitelnost. 2xx s poškozeným JSON nebo ne-objektem je `ApiException(code: invalid_response)`.
- F5: `bootstrap()` při síťové nebo serverové chybě skončí jako `signedOut`, ale refresh token ve `TokenStore` zůstane, takže další start session obnoví. Offline start s platnou session (místo odhlášení použít cache) řeší až F12.
- F5: přidáno mimo výčet plánu: `AppServices` (`data/app_services.dart`, sestavení grafu služeb), `ApexApp(services:)` jako zatím nepoužitý volitelný parametr a `bootstrap()` spuštěný v `main()` bez `await`; placeholder obrazovky ani router se nezměnily, napojení na UI je F6. `LocalStore` je typovaný (`PlansCache`, `PersistedSession`) a navíc má `clearUserData()` pro odhlášení.
- F5: dev smoke test proti `npm run dev` proběhl přes dočasný `flutter test` (ne `dart run`, `ApiClient` importuje `package:flutter/foundation.dart` kvůli `kIsWeb`/`debugPrint`, a ten pod čistým Dartem nejde): registrace tokenovým transportem, plány, modely, refresh vynucený špatným access tokenem (v2 i plain text 401 na `/api/chat/sessions`), logout. Soubor není commitnutý. Android build neproběhl (viz F3).
- F6: `ApexApp(services:)` je teď povinný (ne volitelný) a `buildRouter(AuthService)` bere službu jako parametr; `AppServices` se obrazovkám předává přes malý `InheritedWidget` `ServicesScope` (`widgets/services_scope.dart`), login a register dostávají `AuthService` v konstruktoru. Změna v `data/` žádná.
- F6: logika redirectu je čistá funkce `authRedirect` v `router.dart` (+ `safeRedirectTarget`). Stav `unknown` přesměruje na `/splash?from=<původní poloha>`, takže se po zjištění stavu obnoví i deep link (`/?plan=…`). `redirect` se přijme jen jako cesta začínající `/` bez `//`, zpětného lomítka, řídicích znaků a schématu/hostitele; jinak se použije `/`. Odmítnutý je i `redirect` mířící zpět na `/login`, `/register` nebo `/splash` (smyčka).
- F6: u kořene `/` se `redirect` do loginu nepřidává (`/login`, ne `/login?redirect=%2F`). Odkazy mezi loginem a registrací `redirect` přenášejí (React ho u registrace ignoruje).
- F6: po úspěšném přihlášení formulář nenavigují, přesměruje ho `refreshListenable` v routeru. Po ručním odhlášení vede redirect na `/login?redirect=<poslední cesta>`, takže další přihlášení vrátí na ni.
- F6: odhlášení je v `NavigationRail.trailing` (medium: ikona s tooltipem, expanded: `TextButton.icon`), parametr `AdaptiveScaffold.onSignOut`. Placeholder Settings má dočasně tlačítko „Sign out“, aby šlo odhlásit i na compact; F9 ho nahradí skutečnou obrazovkou Nastavení.
- F6: validace e-mailu je jednoduchý regex (`něco@něco.něco`, ořezané mezery) a platí i u přihlášení; server dál validuje přes zod. Heslo se u přihlášení kontroluje jen na neprázdnost, u registrace ≥ 8. Při odesílání jsou pole `readOnly` (ne `enabled: false`), aby neztratila fokus.
- F6: síťová chyba při přihlášení (`NetworkException`) ukáže „Could not reach the server. Check your connection and try again.“ a nic nemaže. Offline start s uloženým refresh tokenem: `bootstrap()` dál končí jako `signedOut` a uživatel uvidí login; token v `TokenStore` zůstane, ale hláška o tom, že session jen nešlo ověřit, tam není (žádný údaj v `AuthService` by ji nesl). Řeší F12 spolu s použitím cache.
- F6: testovací pomocníci `test/helpers/fake_auth.dart` (`FakeAuth` pro router a obrazovky, `signedInServices` s reálnými službami nad `MockClient`); existující testy shellu v `adaptive_scaffold_test.dart` používají `signedInServices`.
- F6: neověřeno: ruční registrace, odhlášení a přihlášení na Androidu (emulátor, `android-dev.json`) i v prohlížeči (`/app/index.html`) a přetrvání session po restartu (Android: refresh token, web: cookie). Ověřeno jen widget testy a HTTP kódy (`/app/index.html`, `/app/main.dart.js` = 200) proti `npm run dev`.
- F7: přidané závislosti `wakelock_plus ^1.8.2`, `audioplayers ^6.8.1`, `video_player ^2.14.1` (podle §4.3). Domain ani `data/` se nezměnily.
- F7: mimo výčet plánu přidáno: `features/workout/wake_lock.dart` (rozhraní `WakeLock` + `WakelockPlusLock`), `SoundBackend` v `sound_player.dart` (`SoundPlayer` bere backend, produkčně `AudioplayersBackend`), `widgets/async_view.dart` (společný loading/error), `widgets/auth_image.dart` obsahuje i `MediaAccess` (základ URL, `mediaHeaders`, builder videa, aby šly widget testy bez platformních kanálů), `widgets/activity_style.dart` a `widgets/network_video.dart` (jediné místo, které importuje `video_player`). Prázdný stav a „Session complete“ jsou v `workout_screen.dart` a `current_activity_info.dart`, ne v samostatných souborech.
- F7: `WorkoutController` dostává `loadPlans` jako funkci (produkčně `PlansApi.list`), ne `PlansApi`; `?plan=` se předává do `load(planParam:)` a změna `?plan=` za běhu obrazovky (branch drží stav v `IndexedStack`) volá `selectPlan`. Uloženou session s `activityIndex` mimo rozsah plánu (plán se mezitím zkrátil) controller ignoruje a začne od začátku, web by spadl; `domain/workout_session.dart` se kvůli tomu neměnil.
- F7: mezerník: `CallbackShortcuts` je nad `Focus(autofocus)` bez fokusovatelných potomků, takže se spustí jen tehdy, když nic jiného nemá fokus. Fokusované tlačítko se tak aktivuje samo (jako na webu, kde se `BUTTON` ignoruje) a textové pole na jiné obrazovce si mezery ponechá. Klepnutí na prázdné místo obrazovky fokus vrací (`GestureDetector` s `requestFocus`).
- F7: pípnutí `high` a `complete` při doběhnutí plánu hrají současně, každý zvuk má vlastní `AudioPlayer` (jako web, kde jsou dva samostatné `AudioContext`). Audio kontext se nastaví na `duckOthers`, aby pípnutí nezastavilo hudbu uživatele; na webu se nastavení tiše přeskočí.
- F7: `sound-enabled` se na rozdíl od webu (jen stav v paměti, výchozí zapnuto) ukládá a čte z `LocalStore`, podle §4.6.
- F7: kruh se animuje lineárně 1 s (`TweenAnimationBuilder`), jako CSS `transition duration-1000`; v kruhu je pro text scale 1.3 `FittedBox`, aby se čas neořízl. Segmenty průběhu se neanimují.
- F7: náhled videa v galerii je statický první snímek bez autoplay a bez smyčky (odchylka od webu už je v plánu); lightbox přehrává video ve smyčce s vlastními ovládacími prvky (play/pause, posuvník). Na webu `video_player` zřejmě vlastní hlavičky nepoužije, v cookie režimu je ale `mediaHeaders()` prázdné (neověřeno v prohlížeči).
- F7: `Image.network` bez `loadingBuilder`, takže se během načítání ukáže prázdná plocha; chyba načtení ukáže ikonu rozbitého obrázku. Lightbox se zavře klepnutím mimo médium, tlačítkem nebo Esc, šipky vlevo/vpravo listují.
- F7: `test/widgets/router_redirect_test.dart` teď obaluje router do `ServicesScope` (se službami z `signedInServices`), protože `/` už vykresluje `WorkoutScreen`, který si bere služby ze scope; `adaptive_scaffold_test.dart` dostává ze `signedInServices` na `/api/v1/plans` odpověď bez klíče `plans` a obrazovka ukáže chybu s „Try again“, test se tím neláme.
- F7: plány se po úpravě v Adminu na obrazovce Workout samy neobnoví (stav drží `IndexedStack`, `load()` běží jednou při vytvoření). Obnovení po uložení plánu patří do F10; controller má `load()` volatelný opakovaně.
- F7: netestováno: zvuk (`audioplayers` v testech obalen `SoundBackend`), wakelock, přehrání videa a obnova po zabití aplikace na zařízení; `flutter test` je kryje jen přes fakes. Android build neproběhl (viz F3). Čeká na člověka: ruční průchod plánem „HIIT & Endurance Cardio“ na Androidu a v prohlížeči (pípnutí, obrazovka nezhasne, zabití aplikace uprostřed aktivity a znovuotevření, lightbox s obrázkem i videem, Space).
- F7: `tool/gen_beeps.dart` je čistý Dart a jeho test běží v `flutter test` (`test/tool/gen_beeps_test.dart`: hlavička WAV, délky, výška tónu, a shoda commitnutých souborů se generátorem). WAV mají 30 914 / 30 914 / 51 202 B; build je dá na `/app/assets/assets/sounds/*.wav` (HTTP 200 proti `npm run dev`).
- F8: přidané závislosti `youtube_player_iframe ^6.0.2` a `url_launcher ^6.3.3` (podle §4.3). Jediný soubor, který importuje iframe plugin, je `features/videos/youtube_player_view.dart`; `VideosScreen` bere `playerBuilder`, `openUrl` a `loadVideos` jako parametry (v testech stub), produkčně `VideosApi.list` ze `ServicesScope`.
- F8: mřížka je `SliverGrid` s pevnou výškou dlaždice (`mainAxisExtent` spočtená z šířky a text scale), ne s `childAspectRatio`, aby se karta s víceřádkovým názvem při text scale 1.3 nepřetékala. Název je omezen na 2 řádky. Dva sloupce od 840 dp (expanded), jinak jeden; obsah je v `ContentWidth` (max 1080 dp).
- F8: mimo výčet plánu přidáno `RefreshIndicator` (tažení dolů znovu načte videa), protože větev drží stav v `IndexedStack` a videa přidaná v Adminu by se jinak neobjevila (stejný důvod jako u plánů ve F7; automatické obnovení po uložení patří do F10). Přehrávač startuje ztlumený, s tlačítkem fullscreen a `autoPlay`; při přehrání dalšího videa se předchozí karta vrátí k náhledu a její controller se zavře.
- F8: odkaz „YouTube“ používá `launchUrl(..., LaunchMode.externalApplication)` bez `canLaunchUrl`; do `AndroidManifest.xml` se `<queries>` nepřidávaly. Chyba spuštění se tiše ignoruje.
- F8: netestováno: skutečné přehrání iframe na Androidu (WebView) i na webu, fullscreen a otevření aplikace YouTube/prohlížeče; widget testy kryjí jen stav karet, přepínání přehrávače, odkaz (přes `openUrl`) a responzivitu 360/600/840/1280 dp + text scale 1.3. Android build neproběhl (viz F3).
- F8 oprava: na webu po kliknutí na Play karta zešedla (`Null check operator used on a null value`), protože `build-flutter-web.sh` shipnul bundle bez web implementace `youtube_player_iframe_web`. Příčina: cache `flutter/.dart_tool/flutter_build/<hash>/web_plugin_registrant.dart` pro konfiguraci skriptu (Flutter 3.44 už nevypisuje `--pwa-strategy` v `--help`, takže se flag nepředává) zůstala z doby, kdy pluginy byly jen 2, a Flutter ji nepřegeneroval; `WebViewPlatform.instance` zůstala null. Kód ani verze balíčků jsou v pořádku (verze sedí: iframe 6.0.2, iframe_web 3.1.3, webview_flutter 4.14.1). Skript teď před buildem maže `.dart_tool/flutter_build`. Ověřeno v headless Chrome přes CDP na mocku API: před opravou 0 iframe a chyba v konzoli, po opravě iframe `youtube-0` se srcdoc playeru. Skutečné přehrání videa zůstává k ručnímu ověření.
- F7 (oprava po ručním ověření na webu): `AudioplayersBackend` na webu (`kIsWeb`) nahlíží do `AudioPlayer.global` vůbec ne; `setAudioContext` na webu posílal chybu do streamu událostí (`MissingPluginException … audioplayers.global/events`), kterou `try/catch` kolem volání nezachytí. Konfigurace je v `ensureConfigured()` (testovatelné přes parametry `applyContext` a `isWeb`).
- F9: přidaná závislost `intl ^0.20.2` (podle §4.3), použitá jen pro `DateFormat.yMd()` a `yMd().add_jm()` v seznamu tokenů (výchozí locale `en_US`, bez `initializeDateFormatting`). Žádný nový plugin, `registerWith` v `web_plugin_registrant.dart` po buildu je beze změny (audioplayers, secure storage, shared_preferences, url_launcher, video_player, wakelock, youtube iframe).
- F9: téma řeší nový `ThemeController` (`lib/theme_controller.dart`, `ChangeNotifier` nad `LocalStore.theme`), který drží `AppServices.theme`; `ApexApp` ztratil parametr `themeMode` a poslouchá `services.theme`. Hodnoty `light`/`dark` jinak `auto` (neznámá nebo chybějící hodnota = systém), jako web. Téma se při odhlášení nemaže.
- F9: `SettingsScreen` bere `origin` (výchozí `apiBaseUri().origin`) a `onSignOut` (výchozí `AuthService.logout`) jako parametry kvůli testům; router předává `auth.logout`. Dočasné tlačítko „Sign out“ v `_PlaceholderScreen` je pryč (placeholder už nemá `onSignOut`). Nad sekcemi není samostatný nadpis „Settings“ (web ho nemá a kolidoval by s popiskem navigace).
- F9: přidán `widgets/confirm_dialog.dart` (`confirmDialog`, použije ho i Admin). Dialog „Revoke “<name>”?“ má navíc text „Anything using this token will stop working.“ a tlačítka Cancel / Revoke.
- F9: formulář tokenu ořezává mezery a prázdné jméno odmítne klientskou validací („Enter a name for the token.“); web posílal jméno bez ořezu, jen s `required`. Chyba vytvoření ukáže zprávu serveru pod polem, chyba načtení seznamu má vlastní „Try again“ uvnitř sekce (sekce Appearance a Account zůstávají dostupné). Chyba revoke ukáže `SnackBar`.
- F9: seznam tokenů se po vytvoření i revoke načte znovu tiše (bez spinneru). Tlačítko revoke je `IconButton` (48 dp) s tooltipem `Revoke token <name>` (web: `aria-label` stejného znění). Box s příkazem je `Semantics(liveRegion)`, text je `SelectableText`.
- F9: netestováno: skutečné kopírování do schránky na Androidu a v prohlížeči (`Clipboard.setData` je v testech zachycen přes `SystemChannels.platform`; web schránku povoluje jen na HTTPS nebo localhost), vzhled světlého a tmavého tématu a přepnutí „Auto“ podle systému na zařízení. Android build neproběhl (viz F3). Čeká na člověka: ruční vytvoření tokenu, vložení příkazu do Claude Code, revoke, přepnutí tématu s restartem aplikace a odhlášení na Androidu i v prohlížeči.
- F10: kroky F10a–d jsou v jednom commitu (jeden krok = jeden commit podle §0.1). Přidané závislosti `image_picker ^1.2.4` a `http_parser ^4.1.2` (podle §4.3); `web_plugin_registrant.dart` po buildu obsahuje `ImagePickerPlugin.registerWith`. Backend `src/` se nezměnil.
- F10: `AdminPlansController` (seznam, výběr, create/delete/reorder) a `PlanEditorController` (draft) jsou v `lib/state/`, ne v `features/admin/`: drží je `AppServices.admin` a test `lib/data does not import features` zakazuje, aby `data/` importovala `features/`. Controller žije mimo obrazovky, takže výběr i neuložený draft přežijí přechod compact ↔ expanded, přepnutí tabu i sekce. Při odhlášení (`AuthStatus != signedIn`) se `reset()` smaže seznam, výběr i draft.
- F10: dvoupanelový layout (seznam 320 dp | editor) se řídí šířkou těla obrazovky (`LayoutBuilder`, práh 720 dp, `adminTwoPaneMinWidth`), ne třídou okna: u okna 840 dp zbývá po rozbalené liště jen ~584 dp, což by editor stlačilo na ~260 dp. Pod prahem je seznam na celou obrazovku a plán se otevírá jako routa `/admin/plans/:planId` (sub-routa větve `/admin`, takže zůstane spodní navigace i stav větve); když se okno rozšíří nad práh, routa přesměruje na `/admin` s výběrem v controlleru. Přímé otevření `/admin/plans/<id>` (reload na webu) funguje, neexistující id ukáže „This plan no longer exists.“.
- F10: `save()` bere odpověď `PATCH` (úplný plán) jako nový uložený stav a nedělá ještě zvláštní `GET` (plán se nahradí i v seznamu a vyšle se signál); plán neuloží, má-li prázdný název plánu nebo aktivity (klientská hláška „The plan needs a name.“ / „Every activity needs a name.“, server by vrátil 400). Tlačítko Discard je vidět jen při změnách (jako web) a má jediné potvrzení (web ptá dvakrát). `hasUnsavedChanges` je porovnání JSON draftu s uloženou verzí, ne příznak, takže se po vrácení hodnoty zpět změna ztratí. Typ aktivity jde měnit i v editoru (web ho nastavuje jen při přidání); u `rest` se skryje vše mimo název a trvání, u `learning` je „Details“. Dny v týdnu 1–7 jsou `DropdownButtonFormField` (web editor je nemá).
- F10: ReorderableListView pro plány a `SliverReorderableList` pro aktivity používají vlastní úchyt (`ReorderableDragStartListener`, 48 dp) a `onReorderItem`; šipky nahoru/dolů jsou vedle něj jako přístupnostní záloha. Samotné přetažení gestem není widget testem pokryté (testují se šipky a controllery).
- F10: neuložené změny hlídají: výběr jiného plánu a „New“ v seznamu, přepnutí tabu Plans → Videos (listener `TabController` vrátí starý tab a zeptá se, `TabBarView` nemá swipe), tlačítko „Plans“ i systémové zpět v routě editoru (`PopScope`), přepnutí sekce ve spodní liště / rail (`router.dart`, `onSelected` dotaz přes `ServicesScope.maybeOf(context)?.admin`). Zavření okna prohlížeče ani odhlášení se nehlídá.
- F10: obnovení po uložení v Adminu: `ContentSignals` (`AppServices.content.plans` / `.videos`, `ValueNotifier<int>`) se zvýší po create/save/delete/reorder plánu i po změně videa. `WorkoutScreen` na něj volá nové `WorkoutController.refreshPlans()` (tiše, bez loading stavu; rozjetou session drží, jen když se plán nezměnil, upravený plán začne od začátku, smazaný přepne na první, chyba ponechá stávající zobrazení) a `VideosScreen` volá tichý `_fetch`. Tím je splněno odložené obnovení z F7 a F8 (ruční tažení dolů zůstává).
- F10: `ApiClient` dostal `sendJson` (multipart upload s čtením JSON odpovědi, timeout hlaviček i těla) a volitelný `timeout` u `postJson` (AI obrázek 60 s, jinak 15 s); jinak se kontrakt klienta nezměnil. `/api/upload` a `/api/generate-image` vrací chyby jako plain text, které `ApiException.fromResponse` zobrazí jako zprávu.
- F10: `MediaApi.upload` ověřuje před odesláním typ (image/video, jinak podle přípony, když picker MIME nehlásí) a velikost (50 MB) se stejnými hláškami jako web (`domain/media_rules.dart`). `MediaEditor` nahrává soubory po jednom a při chybě pokračuje dalšími (web taky), každý hotový soubor připojí hned (web až po dávce). Tlačítka jsou „Upload“, „Take photo“, „Record video“ (obě jen když `ImagePicker().supportsImageSource(camera)`), „Generate with AI“ (bez názvu aktivity disabled); drag & drop souborů (web) se nepřenáší. Náhledy používají `AuthImage` / `MediaAccess.videoBuilder` s tlačítkem „Remove“ (48 dp) pod náhledem, ne přes něj. `image_picker` je jen v `features/admin/media_picker.dart` (`MediaPicker`), testy ho nahrazují fakem. Média se připojí k aktivitě až uložením plánu; neuložené nahrávky zůstanou na serveru osiřelé, stejně jako na webu.
- F10: správa videí je druhý tab „Videos“ téže obrazovky; validace URL přes `parseYouTubeId` s hláškou „Not a valid YouTube URL.“ před odesláním i z odpovědi serveru, úprava je inline v kartě, smazání přes `confirmDialog` s textem `Delete “<title>”?`, odkaz s YouTube ID otevírá přes `url_launcher` (jako Videos). Miniatura je `Image.network` z `i.ytimg.com` s ikonou při chybě.
- F10: netestováno: skutečný výběr z galerie a kamery (Android: `pickMultipleMedia`, `pickImage`/`pickVideo` s `ImageSource.camera`; web: výběr souboru), ztráta aktivity při zabití aplikace během focení (`retrieveLostData` se neřeší), nahrání větších souborů a AI generování proti skutečnému serveru, přetažení gestem (drag) u plánů a aktivit, skutečný vzhled na zařízení a ruční ověření, že se plán uložený ve Flutteru objeví v React `/admin`. Android build neproběhl (viz F3). Čeká na člověka: průchod „vytvoř plán, přidej 3 aktivity, změň pořadí, nahraj fotku z galerie i z kamery (Android), vygeneruj AI obrázek, ulož“ a kontrola v React `/admin` i ve Flutter timeru.
- F14 (příprava na Google Play): publikace je nově v rozsahu. Přibylo smazání účtu (Nastavení, veřejná stránka `/delete-account`), zásady soukromí `/privacy`, ikony (`scripts/gen-android-icons.mjs`, ikona pro obchod `flutter/store/icon-512.png`) a podpis z `android/key.properties` (vzor `key.properties.example`; bez něj se release podepíše debug klíčem). `plans.owner_id` v migrované DB nemá ON DELETE CASCADE, plány se proto mažou výslovně.
- F14: cíl Assistant je z navigace odebraný, dokud nebude F11b; F11b vrátí položku do `appDestinations` a větev do `router.dart`. Vygenerovaný obrázek jde v aplikaci nahlásit (náhled v administraci a lightbox, pravidla Google Play pro AI obsah); hlášení ukládá `POST /api/v1/reports` do `content_reports` i s kopií obrázku a vypisuje je `npm run reports`.
- F14: produkční doména je `picolino.site` (`env/android-prod.json`), k 25. 12. 2026 na ní běží web z `main`, tedy bez `/api/v1`, `/privacy` a `/delete-account` (404); mobilní aplikace proti ní bude fungovat až po merge a deployi. Release AAB i APK s R8 se ve WSL sestaví (OpenJDK 17, SDK v `/root/Android/Sdk`); na telefonu zatím nevyzkoušené.
- Prostředí: nativní `better-sqlite3` ve WSL je zkompilovaný pro Node 24 (NODE_MODULE_VERSION 137), výchozí `/usr/bin/node` je v22, takže `npm test` pod ním padá (82 testů). Příkazy se pouštěly s `PATH=$HOME/.nvm/versions/node/v24.13.0/bin:$PATH`; nic se nepřebuilovalo.

---

## 12. Rizika a otevřené otázky

| #   | Riziko                                                                                                                          | Dopad / opatření                                                                                                               |
| --- | ------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| R1  | AG-UI protokol `@tanstack/ai` je mladý (0.x) a může se změnit s upgradem balíčku.                                               | Fixtures v testech odhalí změnu. Při upgradu `@tanstack/ai*` znovu nahrát fixtures (F11a).                                     |
| R2  | Streamování SSE na Flutter webu.                                                                                                | Ověřuje F11a bod 5, záloha `fetch_client`.                                                                                     |
| R3  | Rotace refresh tokenu + souběžné požadavky nebo zabití aplikace během refreshe → detekce reuse odhlásí uživatele.               | Single-flight refresh (F5). Zabití během refreshe = jednorázové přihlášení navíc, akceptováno.                                 |
| R4  | `/app/` vs. `sw.js` a directory index v Nitro.                                                                                  | Ověřuje F3 a F13. Fallback je odkaz přímo na `/app/index.html`.                                                                |
| R5  | Android pozastaví Dart timery na pozadí, takže pípnutí nehraje při zamčeném telefonu.                                           | Wakelock drží obrazovku. `reconcile` při návratu dopočítá čas. Zvuk na pozadí (foreground service, notifikace) je mimo rozsah. |
| R6  | Obrázky z `/uploads` v token režimu: hlavička se nastaví při vykreslení, a když access token mezitím vyprší, obrázek vrátí 401. | `errorBuilder` s tlačítkem znovu načíst, které nejdřív obnoví token. Na webu jde o cookie a problém nevzniká.                  |
| R7  | Duplicitní auth logika (`src/server/auth.ts` vs. `src/auth/auth-service.ts`).                                                   | Vědomý dluh. Po F15 přepojit server functions na service, nebo je smazat spolu s React UI.                                     |
| R8  | Snap Flutter jako root ve WSL; Gradle a JDK ve WSL.                                                                             | F0. Když build ve WSL nepůjde, záloha je Flutter SDK na Windows a build z klonu na Windows disku (ne z `\\wsl$`).              |
| R9  | `youtube_player_iframe` na Androidu potřebuje WebView a YouTube může vyžadovat přihlášení („confirm you're not a bot“).         | Záložní odkaz „Open on YouTube“ je vždy viditelný.                                                                             |

Otevřené otázky pro člověka: D15 (applicationId), D16 (produkční doména), D17 (keystore),
souhlas s náklady na API volání v F11a, souhlas se změnou deploy pipeline v F13.
