# Borno Learn — Offline-First LMS Flutter App

An offline-first Flutter mobile application built against the **LMS API** (`https://jobs-task-api.bornocode.com/api/v1` and `wss://jobs-task-api.bornocode.com/ws`) designed for students in areas with unstable or intermittent internet connectivity.

## Key Capabilities

### 1. Authentication & Multi-Device Session Management
- **Login & Student Registration** (`POST /auth/login`, `POST /auth/register`) with `deviceName` tracking and inline validation/API error feedback.
- **Single-Flight Token Refresh** (`POST /auth/refresh`): single-use refresh token rotation protected by an in-flight `Completer` lock so concurrent `401 TOKEN_EXPIRED` requests share one refresh call without triggering `REFRESH_TOKEN_REUSED`.
- **Offline-First Session Restore**: Students who are already signed in can reopen the app completely offline and immediately continue studying cached courses, reading lessons, taking notes, and queueing messages.
- **Password Reset & Security**: Forgot/Reset password with 6-digit email code (`POST /auth/forgot-password`, `POST /auth/reset-password`), Change Password (`POST /me/password`), and Active Devices / Session revocation (`GET /auth/sessions`, `DELETE /auth/sessions/{id}`, `POST /auth/logout-all`).

### 2. Offline-First Sync Engine (`POST /sync/push` + `GET /sync/pull`)
- **Local-First Reads & Writes (Hive)**: All courses, lessons, enrollments, bookmarks, lesson progress, and timestamped study notes are persisted in `LocalDatabase` (`lib/core/storage/local_database.dart`).
- **Persistent Outbox Queue**: Offline actions (`enrollment.upsert/delete`, `bookmark.upsert/delete`, `progress.upsert`, `note.upsert/delete`) are written locally first with a device-generated UUIDv4 `mutationId`.
- **Incremental Cursor Sync**: Pulls changes with `GET /sync/pull?cursor=...` until `hasMore` is `false`, resetting cleanly on `INVALID_CURSOR`, and clearing all user-scoped local data + cursor on logout.
- **Automatic Sync Triggers**: Syncs on login/startup, connectivity restoration, WebSocket `sync.changed` events, app lifecycle resume, and manual Sync Center triggers.
- **Revision Conflict Resolution**: Dedicated **Offline Sync Center** (`SyncCenterScreen`) surfaces `REVISION_CONFLICT` items (e.g., notes edited on two devices) so the student can choose **Keep Server** or **Use Mine** (`baseRev`).

### 3. Real-Time & Offline-Resilient Course Chat
- **Raw WebSocket Client** (`lib/core/network/lms_websocket_client.dart`) implementing the LMS JSON frame protocol (`auth`, `auth.ok`, `course.subscribe`, `course.unsubscribe`, `message.send`, `ack`, `message.created`, `message.deleted`, `typing`, `sync.changed`, `ping`/`pong`).
- **Resilient Reconnect**: Handles close codes `4401` (token refresh & reconnect), `4403` (revoked session logout), and exponential backoff reconnect followed by `GET /courses/{id}/messages?after=lastSeq` catch-up.
- **Offline Message Outbox**: Messages composed offline are queued in Hive with a `clientId` UUIDv4, displayed optimistically as `Queued`, and auto-flushed on reconnect with `clientId` deduplication.

## Running the App

### Prerequisites
- Flutter SDK (`3.44.8` / Dart `^3.12.2`)
- Android SDK (for APK builds / Android emulator)

### Setup & Run
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Build Release APK
```bash
flutter build apk --release
```
Output APK: `build/app/outputs/flutter-apk/app-release.apk`

### Demo Credentials
- **Email**: `student@lms.test`
- **Password**: `password123` (or tap **Use Demo** on the Login screen)
