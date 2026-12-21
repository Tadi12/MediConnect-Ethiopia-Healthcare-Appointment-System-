# MediConnect Ethiopia

**Healthcare Appointment Booking, Facility Verification & Clinic Queue Management Platform**

[![Backend](https://img.shields.io/badge/API-Render-46E3B7?logo=render&logoColor=white)](https://mediconnect-api-lpzi.onrender.com/api/v1/health)
[![Database](https://img.shields.io/badge/Database-Neon%20PostgreSQL-00E599?logo=postgresql&logoColor=white)](https://neon.tech)
[![Mobile](https://img.shields.io/badge/Mobile-Flutter-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Monitoring](https://img.shields.io/badge/Monitoring-Sentry-362D59?logo=sentry&logoColor=white)](https://sentry.io)

MediConnect Ethiopia connects patients with verified hospitals and clinics across Ethiopia while giving doctors, reception staff, facility administrators, and system regulators unified tools for scheduling, QR check-in, live queue tracking, offline sync, reporting, and facility onboarding.

---

## Live Services & Downloads

- **Production API**: `https://mediconnect-api-lpzi.onrender.com/api/v1`
- **Health Check**: [`/api/v1/health`](https://mediconnect-api-lpzi.onrender.com/api/v1/health)
- **API Documentation (Swagger)**: [`/api/docs`](https://mediconnect-api-lpzi.onrender.com/api/docs)
- **Android APK (Release)**: [GitHub Releases](https://github.com/Tadi12/MediConnect-Ethiopia-Healthcare-Appointment-System-/releases/latest)

---

## Platform Capabilities

| Role | Core Capabilities |
| --- | --- |
| **Patient** | Discover verified facilities by specialty, rating, and map distance; book slots for self or dependents; request reschedules; join waitlists; view QR tickets and live queue status; pay consultation deposits via Chapa (test mode) with in-app checkout; sync offline cache. |
| **Doctor** | Review pending appointment requests, reschedule requests, and cancellations; manage today's clinic queue; configure weekly schedules and exceptions; record consultation summaries. |
| **Check-In Staff** | Scan and verify patient QR tickets at reception (`mobile_scanner`) and update arrival/check-in status. |
| **Facility Admin** | Manage facility profile, departments, and staff; monitor appointments across departments; generate and export facility reports. |
| **Facility Applicant** | Register as an applicant, submit facility accreditation applications with documents, and track review decisions. |
| **System Admin** | Review and verify facility applications, issue facility admin invitations, register facilities directly, and oversee platform operations. |

### Localization, Calendar & Accessibility
- **4 Languages**: **English** (`en`), **Amharic** (`am` — አማርኛ), **Afaan Oromo** (`om` — Afaan Oromoo), and **Tigrigna** (`ti` — ትግርኛ).
- **Dual Calendars**: **Gregorian** and **Ethiopian Calendar** date formatting.
- **Accessibility**: Light, dark, and system theme modes; high-contrast light/dark modes; adjustable text scaling; large touch targets; reduced animations; haptic/vibration feedback; spoken notifications (`flutter_tts`); and voice commands (`speech_to_text`).

---

## Architecture

```text
Flutter Mobile App (Android / Windows)
  ├── State & Offline: flutter_bloc, sqflite, flutter_secure_storage, shared_preferences
  ├── Maps & QR: flutter_map, geolocator, qr_flutter, mobile_scanner
  ├── UX & Accessibility: lottie, flutter_tts, speech_to_text, image_picker, file_picker
  └── Telemetry: sentry_flutter
          │
          ▼ HTTPS (REST / JWT)
Node.js + Express + TypeScript API (Render)
  ├── Security: Helmet, CORS, rate limiting, bcryptjs, JWT rotation, HMAC QR tokens
  ├── Background Jobs: Appointment reminders (24h / 2h), waitlist expiry, no-show sweeps
  ├── Integrations: Firebase Admin (FCM push), Brevo (Email OTP), PDFKit (reports), Sentry (@sentry/node), Chapa (test-mode consultation deposits)
  └── Data Access: pg (node-postgres) with transactional SQL & versioned migrations
          │
          ▼ TLS (verify-full)
Neon Serverless PostgreSQL (Pooled)
```

---

## Repository Layout

```text
├── .github/workflows/       # GitHub Actions CI (backend lint/test + mobile analyze/test)
├── backend/                 # Express + TypeScript REST API, SQL migrations, and tests
│   ├── src/
│   │   ├── config/          # Environment loading & configuration
│   │   ├── db/              # pg.Pool setup, SQL migrations, idempotent seed
│   │   ├── middleware/      # Auth, RBAC, and global error handler
│   │   ├── repositories/    # Transactional PostgreSQL repositories
│   │   ├── routes/          # Versioned /api/v1 REST endpoints
│   │   └── services/        # Business logic, scheduler, notifications, Sentry
│   └── tests/               # Automated API, schema, and security isolation tests
└── mobile/                  # Flutter application (Android & Windows)
    ├── android/             # Android Gradle & launch splash configuration
    ├── assets/              # App logos, facility images, fonts, Lottie launch animation
    ├── lib/
    │   ├── core/            # API config, l10n (en/am/om/ti), storage, haptics, voice, Sentry
    │   ├── design/          # Design tokens, theme, reusable UI components
    │   └── features/        # applier, auth, booking, discovery, facility_registration,
    │                        # notifications, patient, qr, reports, schedules, sync
    └── test/                # Flutter widget & unit tests
```

---

## Local Development

### Prerequisites
- **Node.js** `24.x` & **npm**
- **Flutter SDK** `3.x` / **Dart** `3.13+`
- **PostgreSQL** (local or [Neon](https://neon.tech))

### Backend (`backend/`)

```bash
cd backend
npm ci
cp .env.example .env         # Configure DATABASE_URL and secrets
npm run db:migrate           # Apply SQL migrations
npm run db:seed              # Optional: seed sample facilities & accounts
npm run dev                  # Start development server
```

**Verification:**
```bash
npm run lint                 # TypeScript check
npm test                     # Run backend test suite
npm run build                # Compile production bundle + copy SQL migrations to dist/
```

### Mobile (`mobile/`)

```bash
cd mobile
flutter pub get
flutter run
```

To point the mobile client at a custom API or Sentry project:
```bash
flutter run \
  --dart-define=API_BASE_URL=https://mediconnect-api-lpzi.onrender.com/api/v1 \
  --dart-define=SENTRY_DSN=<your-flutter-sentry-dsn> \
  --dart-define=SENTRY_ENVIRONMENT=production
```

**Build Release APK:**
```bash
flutter build apk --release
# Output: mobile/build/app/outputs/flutter-apk/app-release.apk
```

---

## Production Deployment (Render + Neon)

- **Root Directory**: `backend`
- **Build Command**: `npm ci && npm run build`
- **Start Command**: `npm start`
- **Required Environment Variables**:
  - `NODE_ENV=production`
  - `DATABASE_URL` — Neon pooled PostgreSQL connection string (`sslmode=require`)
  - `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `QR_HMAC_SECRET` — 32+ character random secrets
- **Optional Integrations**:
  - `OTP_PROVIDER=brevo`, `BREVO_API_KEY`, `BREVO_SENDER_EMAIL`, `BREVO_SENDER_NAME`
  - `FIREBASE_SERVICE_ACCOUNT_JSON` (single-line service account JSON for FCM push)
  - `SENTRY_DSN`, `SENTRY_ENVIRONMENT=production`, `SENTRY_TRACES_SAMPLE_RATE`
  - `CHAPA_SECRET_KEY` (test key, `CHAPA_TEST_...`), `CHAPA_WEBHOOK_SECRET`, `CHAPA_BASE_URL`, `CHAPA_MODE=test`, `CHAPA_CALLBACK_URL`, `CHAPA_RETURN_URL`, `CHAPA_WEBHOOK_URL` (Chapa consultation deposits)

---

## Security & Reliability

- Strict SSL certificate verification (`rejectUnauthorized: true`) on non-local PostgreSQL connections.
- Role-based access control (`PATIENT`, `DOCTOR`, `CHECK_IN_STAFF`, `FACILITY_ADMIN`, `APPLIER`, `SYSTEM_ADMIN`) with facility-level data isolation.
- Atomic slot booking and rescheduling transactions with idempotency keys to prevent double booking.
- Signed HMAC QR tokens for tamper-resistant clinic check-in.
- End-to-end crash and exception reporting via Sentry across both API and mobile clients.
- Consultation deposits use Chapa test mode only; payments are verified server-side and appointments still require reception approval after payment.
