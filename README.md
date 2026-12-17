# Offline Contacts Manager

An offline-first Flutter contacts application built for an intermediate Flutter
developer take-home assignment. The app uses the local SQLite database as the
authoritative data source and synchronizes queued mutations with DummyJSON when
connectivity returns.

## Main features

- Paginated DummyJSON contact loading with infinite scrolling
- Local-first browse, create, edit, delete, and search
- 350 ms debounced local/API search
- Pull-to-refresh and retry/error states
- Persistent CREATE/UPDATE/DELETE synchronization queue
- Automatic connectivity-triggered synchronization
- Exponential retry backoff and manual retry
- Contact details, reusable form, validation, avatars, and sync status
- Responsive Material 3 light theme

## Technologies

- Flutter stable 3.50.3
- Dart 3.14.3
- Riverpod 3 for state and dependency injection
- Drift and SQLite for persistence
- Dio for DummyJSON API calls
- connectivity_plus for network monitoring
- go_router for navigation
- cached_network_image for avatars
- mocktail and flutter_test for testing

## Installation

1. Install Flutter stable and Android Studio/Android SDK.
2. Clone or copy this project.
3. Run `flutter pub get`.
4. Run `flutter run`.

The project is Android-capable and uses the API
`https://dummyjson.com/users`; no API key is required.

## Architecture

The code follows a layered clean architecture:

```mermaid
flowchart LR
  UI[Presentation: screens, widgets, providers] --> Domain[Domain: entities and repository contract]
  UI --> Router[go_router]
  Domain --> Data[Data: repository implementation]
  Data --> DB[(Drift / SQLite)]
  Data --> API[Dio / DummyJSON]
  Sync[Sync service] --> DB
  Sync --> API
  Connectivity[connectivity_plus] --> Sync
```

- `lib/domain` contains `Contact` and repository contracts.
- `lib/data` contains SQLite, remote API, repository implementation, and sync.
- `lib/presentation` contains screens, reusable widgets, and Riverpod state.
- `lib/core/router` contains route definitions.

## Database design

### `contacts`

Stores `local_id`, optional `remote_id`, name, email, phone, image, age,
gender, address, city, state, country, company, sync status, deletion flag,
created timestamp, and updated timestamp.

### `sync_queue`

Stores operation ID, contact ID, operation type (`CREATE`, `UPDATE`, `DELETE`),
serialized JSON payload, status, retry count, last error, creation timestamp,
and next retry timestamp.

Indexes exist for contact update time and queue status.

## Offline-first behavior

The UI observes local database streams and never reads API response data
directly. Every mutation is written to SQLite before the UI updates. When
offline, create/update/delete operations remain local and queue a mutation.
On connectivity restoration, `SyncService` processes the queue.

API pagination is performed in batches of 10. The repository writes API users
to SQLite. Existing synced records are refreshed; locally pending records are
not overwritten.

## Synchronization queue

Operations are processed by creation order:

- CREATE: posts the payload, writes the returned remote ID, marks synced.
- UPDATE: reads the contact's remote ID, updates remotely, marks synced.
- DELETE: deletes remotely and removes the local record.

The queue is persistent across app restarts. A failed operation remains in the
queue and receives exponential backoff (`2^retryCount`, capped at 300 seconds).
The sync status screen provides manual retry.

## Conflict handling

- **Create offline, then edit:** UPDATE consolidates into the existing CREATE
  payload, so only one CREATE is submitted with the latest values.
- **Create offline, then delete:** CREATE and all queue rows are removed and
  the local record is deleted because it was never remotely created.
- **Edit repeatedly:** prior UPDATE queue rows are replaced by one UPDATE with
  the latest payload.
- **Delete synchronized contact offline:** local deletion is immediate and a
  DELETE operation stores the remote ID for later synchronization.

DummyJSON mutation responses are simulated and not authoritative. The local
SQLite record remains the source of truth.

## Testing

Run:

```powershell
flutter test
flutter analyze
```

Tests currently cover:

- SQLite contact and queue persistence
- Offline create and pending queue
- CREATE edit consolidation
- API pagination deduplication
- Successful synchronization
- Failed synchronization/retry count
- Contact form validation

Approximate test coverage is focused on data/domain behavior and one widget,
not full UI automation. The repository and synchronization tests use mocktail;
the database test uses an in-memory SQLite executor.

### Test execution limitation

This Windows environment blocks `flutter_tester.exe` under Application Control.
The test files compile under `flutter analyze`, but `flutter test` cannot launch
the tester executable here. A Windows administrator must allow the Flutter SDK
and `flutter_tester.exe`, then rerun `flutter test`.

## Completed features

- Offline-first SQLite source of truth
- Paginated API load, local stream, pull refresh
- Search with debounce and stale-response protection
- CRUD and persistent queue
- Connectivity-triggered synchronization
- Retry/backoff and sync status screen
- Form validation and confirmation dialog
- Android debug APK build

## Partial or incomplete features

- Full automated UI/navigation coverage is not present.
- Release APK build is blocked by Windows Application Control in the current
  environment (`gen_snapshot.exe` and `font-subset.exe` are blocked).
- Tests cannot execute in the current Windows policy environment.

## Known issues

- DummyJSON mutations are simulated and do not persist server-side.
- `flutter analyze` has no errors or warnings after ignoring Flutter 3.50's
  informational Material API deprecation hints.
- The app requires a valid Android SDK/NDK to build.

## Assumptions

- The user wants local records to remain authoritative.
- A contact's remote ID is the only remote identity used for update/delete.
- Local create IDs are UUIDs and are never sent as remote IDs.
- A failed sync is retried with backoff and remains visible in the queue.

## Android build

Debug build command:

```powershell
flutter build apk --debug
```

The successful debug APK is at:

`C:\Users\Sujal\ContactsManager\build\app\outputs\flutter-apk\app-debug.apk`

Release build command:

```powershell
flutter build apk --release
```

## GitHub submission

Do not publish or push without explicit permission. To create a public
repository later:

1. Create an empty GitHub repository.
2. Add the remote with `git remote add origin <url>`.
3. Push with `git push -u origin master`.

The project is initialized locally and can be committed without generated
build files.
