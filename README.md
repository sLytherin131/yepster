# Yepster

Flutter app for group chat and split bills in Indonesia, with Firebase backend and Xendit payments (later phases).

## Stack

- **Client:** Flutter 3.x, Material 3, `go_router`, `flutter_riverpod`
- **Backend:** Firebase Auth, Firestore, Cloud Functions, FCM
- **Files:** Supabase Storage (foto profil; tanpa Firebase Blaze)
- **Payments:** Xendit via Cloud Functions only (secrets never in the app)

## Project structure

```
lib/
  main.dart
  app.dart
  firebase_options.dart
  core/           # theme, router, constants
  features/
    auth/
    chat/
    bill/
    payment/
  shared/
functions/        # Cloud Functions (Node 20)
firestore.rules
firestore.indexes.json
```

## Getting started

### Prerequisites

- Flutter SDK 3.x (disarankan **3.16+**; `flutter upgrade` jika `pub get` lambat/OOM)
- Node.js 20 (Cloud Functions + Firebase CLI lokal)
- Firebase project di [Firebase Console](https://console.firebase.google.com) (Blaze untuk Functions production)

### Flutter app

```powershell
cd d:\yepster
flutter pub get
npm install
npm run firebase:login
.\scripts\link_firebase.ps1 -ProjectId NAMA_PROJECT_FIREBASE_ANDA
```

Di **Firebase Console** untuk project Anda:

1. **Authentication** → Sign-in method → aktifkan **Email/Password** (tanpa Phone).
2. **Supabase** → bucket `yepster-media` (public) + policies di `supabase/storage_policies.sql`.
3. **Supabase** → Authentication → Third-Party Auth → Firebase project `yepster-6dd70`.
4. **Supabase SQL Editor** → jalankan `supabase/storage_policies.sql` (cukup untuk upload foto **tanpa Blaze**).

Deploy Cloud Functions **hanya jika** project sudah Blaze (kartu OK):

```powershell
cd d:\yepster\functions; npm run build; cd d:\yepster
npx firebase deploy --only functions:onUserCreate
```

Tanpa Blaze, deploy di atas akan gagal — itu normal. Foto profil tetap bisa lewat Supabase + policies di langkah 4.

Deploy Firestore rules:

```powershell
npm run firebase:deploy:rules
```

### Supabase (foto profil)

1. Dashboard → **Settings → API** → copy **Project URL** (`https://<ref>.supabase.co`) dan **anon/publishable key**.
   Jangan pakai string `postgresql://` — itu koneksi database, bukan URL API.
2. Copy `supabase.local.env.example` → `supabase.local.env` (gitignored), isi kedua nilai.
3. Jalankan app:

```powershell
.\scripts\run_dev.ps1 -Device windows
```

Android application ID: **`com.yepster.app`**

### Fase 1 — Auth & profil (email + ID seperti Discord)

- Daftar / masuk dengan **email + kata sandi** (tanpa nomor telepon).
- Onboarding: nama tampilan + **ID unik** (`@username`, huruf kecil, angka, `_`).
- Profil: edit nama & foto; verifikasi email.
- Cari pengguna berdasarkan ID.

### Firebase deploy (rules & functions)

```powershell
firebase login
firebase use yepster-6dd70
cd d:\yepster\functions; npm install; npm run build; cd d:\yepster
npx firebase deploy --only firestore:rules,firestore:indexes,functions:onUserCreate
```

### Secrets (do not commit)

Set via Firebase Secret Manager or `firebase functions:secrets:set`:

- `XENDIT_SECRET_KEY`
- `XENDIT_WEBHOOK_TOKEN`

## Phase 0 deliverable

- App shell with auth gate (`/login` → `/home` when signed in)
- Login placeholder UI (full Auth in Phase 1)
- Firebase wiring scaffold and baseline Firestore rules
- Cloud Functions skeleton: `onUserCreate`, `createBill`, `xenditWebhook`, `cancelBill`
- GitHub Actions: `flutter analyze` + `flutter test`

## CI

See [.github/workflows/flutter_ci.yml](.github/workflows/flutter_ci.yml).
