---
name: Yepster Android App
overview: Membangun Yepster dari nol sebagai aplikasi Flutter (Android-first) dengan chat real-time berbasis Firebase, fitur split bill, dan pembayaran per peserta via Xendit (e-wallet + VA/QRIS) yang diorchestrasi lewat Cloud Functions — disusun dalam pipeline fitur bertahap dari MVP hingga production.
todos:
  - id: phase-0-scaffold
    content: "Fase 0: Inisialisasi Flutter project, Firebase, struktur folder, CI dasar"
    status: in_progress
  - id: phase-1-auth
    content: "Fase 1: Firebase Auth, profil user, Storage foto"
    status: pending
  - id: phase-2-chat-1v1
    content: "Fase 2: Chat 1:1 real-time Firestore + daftar percakapan"
    status: pending
  - id: phase-3-groups-fcm
    content: "Fase 3: Group chat + FCM push notifications"
    status: pending
  - id: phase-4-media
    content: "Fase 4: Kirim gambar, pagination pesan, polish UX chat"
    status: pending
  - id: phase-5-split-bill-ui
    content: "Fase 5: Split bill logic + UI tanpa pembayaran"
    status: pending
  - id: phase-6-xendit
    content: "Fase 6: Cloud Functions + Xendit Invoice + webhook + Bayar di app"
    status: pending
  - id: phase-7-release
    content: "Fase 7: Security rules, testing sandbox/production, Play Store release"
    status: pending
isProject: false
---

# Rencana Aplikasi Yepster (Flutter + Firebase + Xendit)

## Konteks

Workspace [`d:\yepster`](d:\yepster) masih **kosong** — ini proyek greenfield. Pilihan Anda:

| Keputusan | Pilihan |
|-----------|---------|
| Client | **Flutter** (Android dulu, iOS bisa menyusul) |
| Backend | **Firebase** + **Cloud Functions** (secret Xendit hanya di server) |
| Pasar | **Indonesia** — OVO, GoPay, DANA, VA, QRIS |

> **Catatan Xendit:** Fitur "split bill" di Yepster = **pembagian tagihan antar user dalam obrolan**, bukan [XenPlatform Split Payments](https://docs.xendit.co/docs/split-payments) (routing fee ke sub-account marketplace). Implementasi yang tepat: **satu tagihan → N invoice/link pembayaran** (satu per peserta), status disinkronkan via webhook.

---

## Arsitektur tingkat tinggi

```mermaid
flowchart TB
  subgraph client [Flutter App]
    UI[UI Compose Material 3]
    Chat[Chat Module]
   Bill[Split Bill Module]
    Pay[Payment UI WebView / Deep link]
  end

  subgraph firebase [Firebase]
    Auth[Firebase Auth]
    FS[(Cloud Firestore)]
    Storage[Cloud Storage]
    FCM[FCM Push]
    CF[Cloud Functions]
  end

  subgraph xendit [Xendit]
    Inv[Invoice / Payment Link API]
    WH[Webhooks]
  end

  UI --> Auth
  Chat --> FS
  Bill --> FS
  Bill --> CF
  CF --> Inv
  WH --> CF
  CF --> FS
  Pay --> Inv
  FCM --> client
```

**Prinsip keamanan:** `XENDIT_SECRET_KEY` hanya di Cloud Functions (environment / Secret Manager). App hanya memanggil callable HTTPS functions dengan Firebase ID token.

---

## Stack teknis

| Lapisan | Teknologi |
|---------|-----------|
| UI | Flutter 3.x, Material 3, `go_router`, `flutter_riverpod` |
| Auth | Firebase Auth (email/phone + Google Sign-In opsional fase 2) |
| Chat real-time | Firestore + snapshot listeners; FCM untuk notifikasi background |
| Media chat | Firebase Storage + thumbnail di Firestore |
| Split bill & ledger | Firestore collections terstruktur (lihat model data) |
| Pembayaran | Cloud Functions → Xendit **Invoice API** / **Payment Links** |
| Webhook | HTTPS Cloud Function `xenditWebhook` → verifikasi callback token → update status |
| Lokal | `shared_preferences` / `hive` untuk cache ringan & draft pesan |

**Dependensi Flutter kunci:** `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging`, `cloud_functions`, `cached_network_image`, `image_picker`, `url_launcher` atau `webview_flutter` untuk halaman pembayaran Xendit.

---

## Model data Firestore (inti)

```
users/{userId}
  displayName, photoUrl, phone, xenditCustomerRef (opsional)

chats/{chatId}
  type: direct | group
  memberIds[], title, lastMessage, updatedAt

chats/{chatId}/messages/{messageId}
  senderId, type: text | image | bill
  text?, mediaUrl?, billId?, createdAt

bills/{billId}
  chatId, createdBy, title, totalAmount, currency: IDR
  splitMode: equal | custom | percentage
  participants: [{ userId, amount, status: pending|paid|failed, xenditInvoiceId?, paidAt? }]
  status: draft | active | settled | cancelled
  createdAt

payments/{paymentId}   // audit trail dari webhook
  billId, userId, xenditExternalId, status, rawEventSummary
```

Pesan tipe `bill` di chat menampilkan kartu tagihan dengan tombol "Bayar" per user (hanya invoice milik user yang login).

---

## Alur split bill + Xendit

```mermaid
sequenceDiagram
  participant U as User_A
  participant App as Flutter
  participant CF as CloudFunctions
  participant X as Xendit
  participant WH as Webhook

  U->>App: Buat split bill di group chat
  App->>CF: createBill + hitung pembagian
  CF->>X: Create Invoice per participant (ewallet, VA, QRIS)
  X-->>CF: invoice_url, external_id
  CF-->>App: bill + payment links
  App->>App: Kirim message type=bill ke chat

  Note over App: User_B buka Bayar
  App->>X: Buka invoice_url (WebView / browser)
  X->>WH: invoice.paid
  WH->>CF: Verifikasi + update participants
  CF->>App: Firestore snapshot → UI paid
```

**Channel Xendit (ID):** aktifkan di Dashboard — `OVO`, `DANA`, `GOPAY`, `QRIS`, `BCA`/`MANDIRI` VA (sesuai produk yang diaktifkan). Satu invoice bisa menawarkan beberapa metode; user memilih di halaman Xendit.

**Idempotensi:** `external_id` = `{billId}_{userId}` agar retry create invoice tidak duplikat.

---

## Pipeline fitur (roadmap)

Pipeline di bawah ini adalah urutan delivery yang disarankan — setiap fase menghasilkan build yang bisa diuji internal (TestFlight internal / APK debug).

### Fase 0 — Fondasi (Minggu 1)
- Inisialisasi proyek Flutter `yepster` di [`d:\yepster`](d:\yepster)
- Struktur folder: `lib/core`, `lib/features/auth`, `chat`, `bill`, `payment`, `shared`
- Firebase project: Android app, `google-services.json`, Firestore rules dasar, indeks
- CI ringan: `flutter analyze`, `flutter test` di GitHub Actions (opsional)
- **Deliverable:** app shell + login placeholder

### Fase 1 — Identitas & profil (Minggu 2)
- Firebase Auth: email/password (+ verifikasi email)
- Onboarding: nama, foto profil (Storage)
- Daftar kontak / cari user by phone atau username
- **Deliverable:** user bisa register, edit profil, lihat daftar chat kosong

### Fase 2 — Chat 1:1 (Minggu 3–4)
- Buat chat direct (dedupe by `memberIds` hash)
- Kirim/terima teks real-time, status delivered (read receipt fase berikutnya)
- Daftar percakapan dengan preview pesan terakhir
- **Deliverable:** messaging 1:1 stabil

### Fase 3 — Grup & notifikasi (Minggu 5)
- Group chat: buat grup, tambah/keluarkan member, admin sederhana
- FCM: notifikasi pesan baru saat app background
- **Deliverable:** grup usable untuk konteks split bill

### Fase 4 — Media & UX chat (Minggu 6)
- Kirim gambar (compress → Storage → message)
- Reply / swipe reply (opsional MVP+)
- Pagination pesan (`startAfter` + limit 50)
- **Deliverable:** chat lengkap untuk daily use

### Fase 5 — Split bill (tanpa bayar) (Minggu 7)
- UI buat bill: judul, total, pilih anggota dari `memberIds` grup
- Mode: rata-rata, nominal custom, persentase
- Validasi: jumlah participant = total
- Post message `type=bill` ke chat; layar detail bill
- **Deliverable:** bill tercatat, status semua `pending`

### Fase 6 — Integrasi Xendit (Minggu 8–9)
- Cloud Functions:
  - `createBillPayments` — buat invoice per participant
  - `getPaymentUrl` — refresh link jika expired
  - `xenditWebhook` — handle `invoice.paid`, `invoice.expired`
- Flutter: tombol Bayar → WebView `invoice_url`
- Dashboard bill: progress bar "3/5 sudah bayar"
- **Deliverable:** end-to-end pembayaran di sandbox Xendit

### Fase 7 — Hardening & rilis (Minggu 10+)
- Firestore security rules ketat (hanya member chat yang baca/tulis)
- Rate limit callable functions
- Error handling: gagal bayar, invoice expired, retry
- Mode production Xendit + compliance (privacy policy, ToS)
- Play Store: signing, listing, screenshot
- **Deliverable:** release candidate Android

### Backlog (post-MVP)
- Read receipts, typing indicator
- Voice note, sticker
- Reminder otomatis ke yang belum bayar (FCM scheduled)
- Riwayat transaksi / export PDF
- iOS build dari codebase Flutter yang sama
- Opsional: migrasi ledger bill ke Supabase Postgres jika laporan keuangan kompleks

---

## Struktur modul Flutter (target)

```
lib/
  main.dart
  app.dart
  core/          # theme, router, constants, errors
  features/
    auth/
    chat/
    bill/
    payment/
  shared/        # widgets, models, repositories
```

**Pattern:** feature-first + repository yang membungkus Firestore/Functions (memudahkan testing dengan mock).

---

## Cloud Functions (minimum viable)

| Function | Trigger | Tugas |
|----------|---------|-------|
| `onUserCreate` | Auth trigger | Seed dokumen `users/{uid}` |
| `createBill` | Callable | Validasi member, simpan `bills`, panggil Xendit |
| `xenditWebhook` | HTTP POST | Verifikasi `x-callback-token`, update `bills.participants` |
| `cancelBill` | Callable | Batalkan invoice aktif di Xendit (jika API mendukung) |

Runtime: **Node.js 20** + `firebase-functions` v2 + SDK `xendit-node` resmi.

---

## Firestore Security Rules (garis besar)

- `users`: read jika authenticated; write hanya `request.auth.uid == userId`
- `chats`: read/write hanya jika `request.auth.uid in resource.data.memberIds`
- `messages`: create hanya jika sender = auth uid dan user adalah member chat
- `bills`: read jika user ada di `participants` atau `createdBy`; write create via Cloud Function saja untuk field `xenditInvoiceId` (client tidak boleh menulis status `paid` langsung)

---

## Environment & akun yang perlu disiapkan

1. **Firebase** — project baru `yepster` (Blaze plan untuk Cloud Functions)
2. **Xendit** — akun sandbox + API keys (public untuk app jika perlu, secret di Functions)
3. **Google Play Console** — untuk distribusi (fase 7)
4. File lokal (jangan commit): `.env` / Firebase secrets untuk `XENDIT_SECRET_KEY`, `XENDIT_WEBHOOK_TOKEN`

---

## Risiko & mitigasi

| Risiko | Mitigasi |
|--------|----------|
| Secret key bocor di APK | Semua charge/invoice hanya via Cloud Functions |
| Race condition webhook | Transaksi Firestore + `external_id` unik |
| Invoice expired | Tombol "Buat link baru" panggil `getPaymentUrl` |
| Compliance data pembayaran | Jangan simpan detail kartu; hanya status + ID Xendit |

---

## Langkah implementasi pertama (setelah plan disetujui)

1. `flutter create yepster` + konfigurasi package `com.yepster.app`
2. Tambah Firebase ke Android (`flutterfire configure`)
3. Scaffold `go_router` + auth gate
4. Deploy Functions skeleton + webhook endpoint sandbox
5. Mulai **Fase 1** sesuai pipeline di atas
