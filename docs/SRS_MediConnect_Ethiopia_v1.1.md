# Software Requirements Specification (SRS)
## MediConnect Ethiopia – Healthcare Appointment System

**Document ID:** MCE-SRS-2026-001  
**Version:** 1.1 (Reconciled & Updated for Email Login + Brevo OTP)  
**Date:** December 6, 2026  
**Standards:** IEEE Std 29148-2018 & IEEE Std 830-1998  
**Target Program:** 4th-Year B.Sc. in Software Engineering (Mobile Application Development Project)

---

### Document Control & Revision History

| Version | Date | Author(s) | Description of Changes |
| :--- | :--- | :--- | :--- |
| 0.1 | Nov 15, 2026 | [Author Name] | Initial outline, scope definition, and actor identification. |
| 0.5 | Nov 25, 2026 | [Author Name] | Added functional/non-functional requirements, database schema, and Ethiopian context. |
| 1.0 | Dec 4, 2026 | [Author Name] | Completed baseline SRS, UML/DFD/ERD models, OpenAPI summary, and traceability matrix. |
| **1.1** | **Dec 6, 2026** | **[Author Name]** | **Reconciled v1.0 specs; updated auth to use unique Ethiopian phone (`phone_e164`) for patient identification, mandatory `email` for login, and Brevo transactional email API for OTP delivery (`OQ-01` resolved).** |

---

## 1. Introduction

### 1.1 Purpose
This Software Requirements Specification (SRS) defines the authoritative functional, non-functional, external interface, database, API, and operational requirements for **MediConnect Ethiopia – Healthcare Appointment System**. Prepared in compliance with IEEE Std 29148-2018 and IEEE Std 830-1998, it governs system architecture, PostgreSQL schema design, Node.js REST API development, Flutter mobile development, and automated verification.

### 1.2 Scope
MediConnect Ethiopia is an offline-capable mobile healthcare appointment platform backed by a centralized REST API and PostgreSQL database. It connects patients across Ethiopia with verified hospitals, clinics, and licensed healthcare professionals.

#### In-Scope Capabilities (v1.1)
* User registration with **unique Ethiopian phone number (`phone_e164`)** for patient identification, **mandatory email** for login, and **Brevo Email OTP** verification.
* Role-Based Access Control (RBAC) and profile management.
* Discovery, filtering, bookmarking, and map view of verified facilities and doctors.
* Doctor schedule & exception management, slot generation, and double-booking prevention.
* Policy-driven appointment booking (Auto-Confirm vs. Manual Triage), approval, rescheduling, cancellation, and history.
* HMAC-SHA256 signed QR code generation and staff camera check-in.
* Localized push/in-app notifications and reminders (English & Amharic).
* Offline SQLite caching and conflict-safe synchronization (`sync_queue`).
* Post-visit patient ratings/reviews and role-scoped administrative dashboards, reports (CSV/PDF), and audit logs.

#### Explicit Exclusions (Out of Scope v1.1)
* Online payments or mobile money gateways (e.g., Telebirr, CBE Birr).
* Full-scale Electronic Medical Records (EMR), clinical charting, or e-prescriptions.
* Telemedicine video/audio consultations or live medical chat.
* AI symptom checking or automated clinical triage.
* Direct integration with third-party hospital ERPs or national registries.
* Paid SMS gateway integration in v1.1 (abstracted behind `OtpService` for future production upgrade).

### 1.3 Definitions, Acronyms, and Abbreviations

| Term / Acronym | Definition |
| :--- | :--- |
| **ACID** | Atomicity, Consistency, Isolation, Durability — database transaction guarantees. |
| **ARB** | Application Resource Bundle — localization format used in Flutter (English/Amharic). |
| **BLoC** | Business Logic Component — reactive state management pattern for Flutter. |
| **Brevo** | Transactional email API provider (formerly Sendinblue) used for v1.1 OTP delivery. |
| **EAT / EC** | East Africa Time (`Africa/Addis_Ababa`, UTC+03:00) / Ethiopian Calendar (Ge'ez). |
| **FCM** | Firebase Cloud Messaging — push notification delivery service. |
| **HMAC-SHA256** | Hash-based Message Authentication Code used to cryptographically sign QR tokens. |
| **JWT / RBAC** | JSON Web Token (stateless auth) / Role-Based Access Control. |
| **OTP** | One-Time Password (6-digit numeric verification code). |
| **UUID** | Universally Unique Identifier (128-bit) used for primary keys and idempotency keys. |

### 1.4 References
1. IEEE. (2018). *ISO/IEC/IEEE 29148:2018 – Systems and software engineering — Requirements engineering*.
2. IEEE. (1998). *IEEE Std 830-1998 – Recommended Practice for Software Requirements Specifications*.
3. ISO/IEC. (2011). *ISO/IEC 25010:2011 – Software Quality Requirements and Evaluation (SQuaRE)*.
4. OWASP Foundation. (2023). *OWASP Mobile Application Security Verification Standard (MASVS) v2.0*.
5. W3C. (2018). *Web Content Accessibility Guidelines (WCAG) 2.1*.

---

## 2. Overall Description

### 2.1 Product Perspective
MediConnect Ethiopia is a self-contained five-tier client-server mobile platform:
1. **Presentation Tier (Mobile Client):** Flutter + Material 3 + BLoC (`flutter_bloc`).
2. **Local Persistence Tier:** Embedded SQLite (`sqflite` / Drift) for offline directory/QR caching and FIFO `sync_queue`.
3. **Application Tier:** Node.js + Express.js / NestJS (TypeScript) REST API publishing an OpenAPI 3.0 contract.
4. **Data Tier:** PostgreSQL 15+ with ACID transactions, row-level locking (`SELECT FOR UPDATE`), and partial unique indexes.
5. **External Services Tier:** Brevo Transactional Email API (OTP & password reset), Firebase Cloud Messaging (FCM push), and OpenStreetMap (map tiles).

### 2.2 User Classes and Characteristics

| User Class | Primary Responsibilities | Access Scope |
| :--- | :--- | :--- |
| **Patient** | Registers with unique phone + email, verifies email via Brevo OTP, searches verified facilities/doctors, books/manages appointments, displays QR codes, submits post-visit reviews. | Own profile, bookings & reviews; public verified directories. |
| **Doctor** | Manages profile, weekly schedules & exceptions (per policy), approves/rejects requests, scans QR codes (if permitted), marks visits completed or missed. | Own profile, schedules, and assigned visits. |
| **Hospital / Clinic Admin** | Manages facility info, departments, doctors, policies, schedules, approvals, and facility CSV/PDF reports. | Strictly scoped to assigned facility. |
| **Facility Check-In Staff** | Front-desk personnel scanning patient QR codes and executing arrival check-ins (auxiliary role; may be combined with Receptionist permissions where configured). | Daily confirmed queue & check-in for assigned facility. |
| **System Administrator** | Verifies/activates/suspends facilities, manages platform users/roles/specializations, monitors audit logs, generates system reports. | Platform-wide governance. |

### 2.3 Operating Environment & Ethiopian Context
* **Mobile Runtime:** Targets Android 8.0 (API 26)+ devices (minimum 2 GB RAM) over intermittent 2G/3G/4G/Wi-Fi networks (cross-platform Flutter codebase also compatible with iOS 14.0+).
* **Development Server Environment:** Windows 10/11 PC running Node.js (LTS v20+), PostgreSQL 15+ (native Windows service or Docker Desktop), and Flutter SDK with Android Studio / Android Emulator or physical USB-debugging Android device.
* **Production / Staging Server Environment:** Linux (Ubuntu LTS 22.04+) running Node.js (LTS v20+) behind an Nginx reverse proxy (SSL/TLS 1.3 termination) and PostgreSQL 15+.
* **Ethiopian Identity & Locale:**
  * Ethiopian mobile number validation (`+2519XXXXXXXX`, `+2517XXXXXXXX`, `09...`, `07...` normalized to E.164 `+251...`) used as a **unique patient identifier**.
  * **Mandatory Email + Brevo OTP:** Eliminates paid SMS gateway and telecom licensing blockers in v1.1 while preserving `phone_e164` uniqueness for clinic lookup and future SMS fallback.
  * **Time & Calendar:** UTC storage in PostgreSQL; `Africa/Addis_Ababa` (EAT, UTC+3) display with optional Ethiopian Calendar (Ge'ez) UI toggle.
  * **Localization:** Runtime English & Amharic switching via Flutter ARB files.

### 2.4 Technology Stack

| Component | Selected Technology | Justification |
| :--- | :--- | :--- |
| Mobile Framework | Flutter & Dart | Native ARM performance on entry-level Android phones; Ethiopic Unicode support. |
| UI Design System | Material 3 | Accessible contrast defaults, light/dark themes, adaptive layouts. |
| State Management | BLoC (`flutter_bloc`) | Predictable unidirectional state transitions and testability for sync & booking flows. |
| Local Database | SQLite (`sqflite` / Drift) | Lightweight ACID embedded store for offline caches and `sync_queue`. |
| Backend API | Node.js + Express.js / NestJS (TS) | Fast, modular REST development with OpenAPI 3.0 / Swagger integration. |
| Main Database | PostgreSQL 15+ | Row-level locks (`FOR UPDATE`) and partial unique indexes prevent double bookings. |
| Authentication & OTP | JWT (Access + Refresh) + **Brevo Email API** | Stateless mobile auth + free-tier transactional email OTP (300/day). |
| Push & Maps | FCM HTTP v1 + OpenStreetMap | Reliable push delivery with in-app inbox fallback; open map tiles. |

---

## 3. Specific Requirements

### 3.1 Functional Requirements

#### Module A: User Authentication, Identity & Account Management
* **FR-001 (Must):** Allow Patient registration with **full name**, **unique valid Ethiopian phone number** (`+2519...` / `+2517...` normalized to E.164), **mandatory unique email address**, **password**, DOB, and gender.
* **FR-002 (Must):** Validate uniqueness of both normalized `phone_e164` and `email` during registration (returning HTTP `409 Conflict` with field-specific errors on duplicate).
* **FR-003 (Must):** Upon registration, generate a 6-digit numeric OTP (valid for **10 minutes**, hashed at rest) and dispatch it to the user's **email via Brevo Transactional Email API** to activate the account (`is_email_verified = true`).
* **FR-004 (Must):** Support OTP resend with cooldown (minimum 60 seconds) and max verification attempts (5 attempts per OTP).
* **FR-005 (Must):** Authenticate all user roles via **email and password** (and optionally allow `phone_e164` + password), issuing JWT access and refresh tokens. Require `is_email_verified = true` before issuing full session tokens.
* **FR-006 (Must):** Support secure logout by revoking the active refresh token on the backend and clearing local secure storage.
* **FR-007 (Must):** Provide password recovery and reset via time-limited (max 10 min) 6-digit OTP sent to the user's verified email via **Brevo**.
* **FR-008 (Must):** Enforce Role-Based Access Control (RBAC) on every protected API endpoint (HTTP `403 Forbidden` on violation).
* **FR-009 (Must):** Allow users to update permitted profile fields (language preference, calendar preference, full name) without self-modifying roles or verification flags.
* **FR-010 (Must):** Abstract OTP delivery behind an `OtpProvider` interface (`BrevoEmailOtpProvider` active in v1.1; `AfroMessageSmsOtpProvider` / `MockOtpProvider` supported via configuration).

#### Module B: Healthcare Facility Discovery
* **FR-011 (Must):** Display a paginated directory of active, System-Admin-verified hospitals and clinics.
* **FR-012 (Must):** Support case-insensitive search of facilities by name, city, sub-city, or region.
* **FR-013 (Must):** Allow filtering facilities by facility type, medical specialization, consultation fee range (ETB), and available departments.
* **FR-014 (Must):** Display facility details: verification badge, address, phone, hours, departments, approval policy, average rating, and affiliated doctors.
* **FR-015 (Should):** Display verified healthcare facilities as interactive map pins using stored coordinates (OpenStreetMap).
* **FR-016 (Could):** Compute and display approximate distance from Patient location when GPS permission is granted.
* **FR-017 (Should):** Allow Patients to bookmark facilities/doctors and submit a 1–5 star rating and review after a `Completed` appointment.

#### Module C: Doctor Discovery & Management
* **FR-018 (Must):** Allow Patients to browse and search active doctors by full name.
* **FR-019 (Must):** Allow filtering doctors by specialization, affiliated facility, consultation fee, and next available date.
* **FR-020 (Must):** Display doctor profiles: qualifications, specialties, facility/department, spoken languages, consultation fee (ETB), and schedules.
* **FR-021 (Must):** Allow Hospital/Clinic Administrators to create, update, assign, or deactivate affiliated doctors.
* **FR-022 (Should):** Allow Doctors to update permitted biographical details subject to facility policy.

#### Module D: Appointment Slot & Schedule Management
* **FR-023 (Must):** Allow Doctors (if permitted) and Facility Admins to define recurring weekly working schedules, breaks, and slot durations (15, 20, or 30 min).
* **FR-024 (Must):** Allow Doctors and Facility Admins to log schedule exceptions (leaves, holidays, emergency overrides) and trigger bulk rescheduling/cancellation alerts if existing bookings conflict.
* **FR-025 (Must):** Automatically generate/compute bookable slots and prevent overlapping schedules for a doctor.
* **FR-026 (Must):** Display real-time available slots before booking, rendered in Gregorian or Ethiopian Calendar (EAT).
* **FR-027 (Must):** Enforce atomic DB row locking (`SELECT FOR UPDATE`) and partial unique indexes to prevent concurrent double booking.
* **FR-028 (Must):** Allow Facility Admins to configure approval policy (`MANUAL` vs. `AUTO_CONFIRM`) and cancellation/reschedule notice windows (default: 2 hours prior).

#### Module E: Appointment Booking & Management
* **FR-029 (Must):** Allow Patients to request an appointment by selecting facility, doctor, available slot, visit type (Initial/Follow-Up), and optional reason.
* **FR-030 (Must):** Record submitted requests as `Pending` (Manual policy) or `Confirmed` (Auto-Confirm policy); never confirm offline.
* **FR-031 (Must):** Allow authorized Doctors or Facility Admins to Approve or Reject (with mandatory reason) `Pending` requests.
* **FR-032 (Must):** Persist appointment states across the lifecycle: `Pending`, `Approved`, `Confirmed`, `Rejected`, `Cancelled`, `Checked-In`, `Completed`, `Missed` (plus scheduled auto-expiry of stale `Pending` requests after configurable review window, e.g., 24h or 2h before slot).
* **FR-033 (Must):** Allow Patients to cancel within the facility notice window, releasing the slot back to availability.
* **FR-034 (Must):** Allow Patients to reschedule to a new available slot per policy, atomically releasing the old slot.
* **FR-035 (Must):** Allow Doctors/Admins to mark `Checked-In` visits `Completed` or expired `Confirmed` visits `Missed`.
* **FR-036 (Must):** Maintain immutable chronological appointment history filterable by status and date range.
* **FR-037 (Should):** Prevent a Patient from holding two overlapping active appointments at the exact same time.

#### Module F: QR Code Appointment Verification & Check-In
* **FR-038 (Must):** Generate a unique, single-use HMAC-SHA256 signed QR token whenever an appointment is `Confirmed`.
* **FR-039 (Must):** Render the QR code on the Patient appointment detail screen and cache it locally in SQLite for offline display.
* **FR-040 (Must):** Provide authorized Check-In Staff, Doctors, and Facility Admins with an in-app camera QR scanner.
* **FR-041 (Must):** Verify scanned QR payload strictly on the backend: HMAC signature, facility match, `Confirmed` state, expiry, and unused status.
* **FR-042 (Must):** Mark valid QR record as `USED` with staff ID and server timestamp, create a check-in record, and transition appointment to `Checked-In`.
* **FR-043 (Must):** Reject forged, wrong-facility, expired, cancelled, or reused QR codes and log the attempt to `audit_logs`.
* **FR-044 (Must):** Immediately revoke active QR tokens if a `Confirmed` appointment is cancelled or rescheduled.
* **FR-045 (Must):** Allow Check-In Staff to execute an authorized manual fallback check-in (by reference code or patient `phone_e164`) when camera scanning is unavailable, and view the real-time daily check-in queue.

#### Module G: Notifications & Reminders
* **FR-046 (Must):** Notify Patients on submission, approval, confirmation, rejection, cancellation, reschedule, and check-in.
* **FR-047 (Must):** Notify Doctors and Facility Admins of new `Pending` requests and Patient cancellations.
* **FR-048 (Must):** Send automated pre-appointment reminders (default 24h and 2h prior in `Africa/Addis_Ababa`).
* **FR-049 (Must):** Deliver notifications via FCM Push and persistent In-App Inbox localized in English or Amharic.
* **FR-050 (Should):** Track delivery status and retry failed push dispatches up to 3 times with exponential backoff.

#### Module H: Offline Support & Synchronization
* **FR-051 (Must):** Cache synced facilities, doctors, appointment history, and confirmed QR codes in local SQLite.
* **FR-052 (Must):** Queue permitted offline actions (profile updates, bookmarks, read receipts, draft booking requests, cancellations) with UUID idempotency keys in `sync_queue`.
* **FR-053 (Must):** Prohibit confirming offline appointment drafts locally; confirmation comes solely from the backend.
* **FR-054 (Must):** Automatically trigger background sync on reconnect (plus manual "Sync Now") to push/pull updates.
* **FR-055 (Must):** Use server-side idempotency keys to guarantee zero duplicate appointments during sync retries.
* **FR-056 (Must):** Apply server-authoritative (Server-Wins) conflict resolution and display clear conflict explanations to users.
* **FR-057 (Must):** Display persistent connectivity/sync status badge and last-synced timestamp in the mobile UI.

#### Module I: Administration & Reporting
* **FR-058 (Must):** Allow System Admins to register, verify, activate, or suspend facilities and assign Facility Admins.
* **FR-059 (Must):** Allow System Admins to manage platform user accounts, roles, specializations, and account deactivations.
* **FR-060 (Must):** Allow Facility Admins to manage their departments, specializations, staff, and schedules.
* **FR-061 (Must):** Provide role-scoped dashboards for bookings, approvals, check-ins, completions, and no-show/cancellation rates.
* **FR-062 (Should):** Allow authorized Admins to generate and export summary reports (CSV/PDF) by date range, and log every export event in `audit_logs`.

---

### 3.2 Non-Functional Requirements

| ID | Category | Measurable Requirement & Acceptance Criteria |
| :--- | :--- | :--- |
| **NFR-001** | Performance | 95% of standard read/write API requests complete within 500–800 ms under 100+ concurrent users. |
| **NFR-002** | Performance | QR scan parsing and backend check-in validation complete within 1,500 ms over 3G/4G. |
| **NFR-003** | Performance | Flutter Android app cold-starts to interactive home screen within 3.0 seconds on mid-range devices. |
| **NFR-004** | Network Efficiency | Paginated JSON list payloads (20 items/page) shall not exceed 50 KB compressed (Gzip/Brotli). |
| **NFR-005** | Security | Passwords and OTPs hashed with Argon2id or bcrypt (cost >= 12); zero plaintext storage or logging. |
| **NFR-006** | Security | JWT access tokens expire in 15 min; refresh tokens rotate and expire in 14 days (revoked on logout). |
| **NFR-007** | Security | Auth & OTP endpoints rate-limited to max 5 failed attempts per 15 minutes per IP/account. |
| **NFR-008** | Security | QR payloads signed with HMAC-SHA256 (256-bit key); 100% of tampered payloads rejected. |
| **NFR-009** | Authorization | 0% unauthorized cross-facility data access verified via automated RBAC security tests. |
| **NFR-010** | Data Integrity | 0 double bookings under 20+ simultaneous booking requests targeting the same doctor & slot. |
| **NFR-011** | Availability | Backend API and PostgreSQL achieve >= 99.0% availability during clinic hours (06:00–21:00 EAT). |
| **NFR-012** | Offline Availability | 100% of previously synced appointments and QR codes remain viewable in Airplane Mode. |
| **NFR-013** | Sync Reliability | 0% duplicate appointment creation across repeated/interrupted offline sync submissions. |
| **NFR-014** | Usability | First-time Patients complete registration, facility search, and booking request in <= 3 minutes. |
| **NFR-015** | Accessibility | WCAG 2.1 AA contrast (>= 4.5:1), >= 48x48 dp touch targets, and up to 130% font scaling without overflow. |
| **NFR-016** | Maintainability | Clean Architecture (mobile) & Controller-Service-Repository (backend) with >= 70% unit/integration test coverage on core booking/QR/sync/auth logic. |
| **NFR-017** | Compatibility | Installs and runs cleanly on Android 8.0 (API 26) through Android 15 (API 35) with >= 2 GB RAM. |
| **NFR-018** | Data Privacy | Mandatory HTTPS (TLS 1.2/1.3), Android Keystore / iOS Keychain for token storage, and strict PII minimization. |

---

## 4. Database Requirements (PostgreSQL + SQLite)

### 4.1 Core PostgreSQL Entities

| Entity | PK / Key FKs | Key Attributes & Integrity Constraints |
| :--- | :--- | :--- |
| **`users`** | PK: `user_id` (UUID) | `phone_e164` (**NOT NULL, UK** — unique patient/user identifier), `email` (**NOT NULL, UK** — login & Brevo OTP target), `password_hash`, `role` (ENUM), `preferred_lang`, `calendar_pref`, `is_email_verified` (BOOL, default `false`), `is_phone_verified` (BOOL, default `false`), `is_active`, `created_at` |
| **`email_otps`** | PK: `otp_id` (UUID) \| FK: `user_id` | `otp_hash`, `purpose` (`REGISTER` \| `PASSWORD_RESET`), `expires_at` (`TIMESTAMPTZ`), `attempts` (INT), `used_at` (`TIMESTAMPTZ`, nullable) |
| **`patients`** | PK: `patient_id` (UUID) \| FK: `user_id` | `full_name`, `date_of_birth`, `gender`, `address`, `emergency_contact`. 1:1 with `users`. |
| **`healthcare_facilities`** | PK: `facility_id` (UUID) \| FK: `verified_by` | `name`, `facility_type`, `city`, `sub_city`, `lat`/`lng`, `approval_policy` (`MANUAL`/`AUTO_CONFIRM`), `cancel_window_hours`, `verification_status`, `average_rating` |
| **`departments`** | PK: `department_id` (UUID) \| FK: `facility_id` | `name`, `description`, `is_active`. Unique `(facility_id, name)`. |
| **`specializations`** | PK: `specialization_id` (UUID) | `name_en` (UK), `name_am`, `description`. Bilingual lookup catalog. |
| **`doctors`** | PK: `doctor_id` (UUID) \| FK: `user_id`, `facility_id`, `department_id`, `specialization_id` | `full_name`, `qualification`, `license_number` (UK), `consultation_fee_etb`, `bio`, `spoken_languages`, `is_active` |
| **`doctor_schedules`** | PK: `schedule_id` (UUID) \| FK: `doctor_id`, `facility_id` | `day_of_week` (0–6) / `schedule_date`, `start_time`, `end_time`, `break_start`, `break_end`, `slot_duration_min`, `is_active` |
| **`schedule_exceptions`** | PK: `exception_id` (UUID) \| FK: `doctor_id` | `exception_date`, `is_available`, `custom_start_time`, `custom_end_time`, `reason` |
| **`appointment_slots`** | PK: `slot_id` (UUID) \| FK: `schedule_id`, `doctor_id` | `slot_start_utc`, `slot_end_utc` (`TIMESTAMPTZ`), `status` (`AVAILABLE`/`RESERVED`/`BOOKED`/`BLOCKED`), `version`. Unique `(doctor_id, slot_start_utc)`. |
| **`appointments`** | PK: `appointment_id` (UUID) \| FK: `patient_id`, `doctor_id`, `facility_id`, `slot_id` | `reference_code` (UK), `idempotency_key` (UK), `visit_type`, `reason`, `status` (ENUM). Partial unique index `idx_unique_active_slot` on `(doctor_id, slot_id) WHERE status IN ('Pending', 'Approved', 'Confirmed', 'Checked-In')`. |
| **`qr_verification_records`** | PK: `qr_id` (UUID) \| FK: `appointment_id`, `verified_by` | `token_hash` (UK), `signature_hmac`, `status` (`ACTIVE`/`USED`/`REVOKED`/`EXPIRED`), `expires_at` |
| **`check_in_records`** | PK: `check_in_id` (UUID) \| FK: `appointment_id` (UK), `facility_id`, `staff_id` | `check_in_method` (`QR_SCAN`/`MANUAL_FALLBACK`), `checked_in_at` (`TIMESTAMPTZ`) |
| **`notifications`** | PK: `notification_id` (UUID) \| FK: `recipient_user_id`, `appointment_id` | `title_en`/`am`, `body_en`/`am`, `channel`, `delivery_status`, `retry_count`, `is_read`, `sent_at` |
| **`reviews`** | PK: `review_id` (UUID) \| FK: `appointment_id` (UK), `patient_id`, `facility_id`, `doctor_id` | `rating` (1–5), `comment`, `created_at` |
| **`audit_logs`** | PK: `log_id` (UUID) \| FK: `actor_user_id` | `action`, `entity_type`, `entity_id`, `metadata` (JSONB), `ip_address`, `created_at`. Append-only. |

### 4.2 Client-Side SQLite Sync Schema
```sql
CREATE TABLE sync_queue (
  id TEXT PRIMARY KEY,          -- UUID idempotency key
  action_type TEXT NOT NULL,    -- e.g., BOOKING_DRAFT, CANCEL_REQUEST, BOOKMARK
  payload_json TEXT NOT NULL,
  status TEXT NOT NULL,         -- PENDING_SYNC, APPLIED, CONFLICT, FAILED
  retry_count INTEGER DEFAULT 0,
  created_at INTEGER NOT NULL
);
```

---

## 5. API Architecture & Key Endpoints (`/api/v1/`)

| Module | Method & Endpoint | Access Role | Description |
| :--- | :--- | :--- | :--- |
| **Auth** | `POST /api/v1/auth/register` | Public | Registers user with unique `phone_e164` & `email`, hashes password, dispatches 6-digit OTP via **Brevo**. |
| **Auth** | `POST /api/v1/auth/verify-otp` | Public | Validates `email` + 6-digit OTP and sets `is_email_verified = true`. |
| **Auth** | `POST /api/v1/auth/resend-otp` | Public | Re-dispatches Brevo email OTP (rate-limited, 60s cooldown). |
| **Auth** | `POST /api/v1/auth/login` | Public | Authenticates via `email` (or `phone_e164`) + `password`; returns JWT access + refresh tokens. |
| **Auth** | `POST /api/v1/auth/forgot-password` | Public | Sends password-reset OTP to verified `email` via **Brevo**. |
| **Auth** | `POST /api/v1/auth/reset-password` | Public | Verifies Brevo OTP and updates `password_hash`. |
| **Auth** | `POST /api/v1/auth/refresh` | Authenticated | Rotates refresh token and issues a new access token. |
| **Auth** | `POST /api/v1/auth/logout` | Authenticated | Revokes active refresh token on backend. |
| **Facilities** | `GET /api/v1/facilities` | Public / Auth | Paginated verified facilities filtered by location, specialty, fee, and type. |
| **Facilities** | `GET /api/v1/facilities/{id}` | Public / Auth | Facility profile, departments, doctors, approval policy, and reviews. |
| **Facilities** | `POST /api/v1/facilities` | Facility Admin | Submits a new healthcare facility for System Admin verification. |
| **Doctors & Slots** | `GET /api/v1/doctors/{id}/slots?date=YYYY-MM-DD` | Authenticated | Returns real-time available slots for a doctor on a given date. |
| **Doctors & Slots** | `PUT /api/v1/doctors/{id}/schedules` | Doctor / Facility Admin | Configures recurring weekly schedules and slot durations. |
| **Doctors & Slots** | `POST /api/v1/doctors/{id}/exceptions` | Doctor / Facility Admin | Creates leave/holiday/override and triggers conflict triage. |
| **Appointments** | `POST /api/v1/appointments` | Patient | Submits booking with `idempotency_key` inside ACID `FOR UPDATE` transaction. |
| **Appointments** | `GET /api/v1/appointments/my` | Patient / Doctor | Paginated appointment history (`Upcoming`, `Completed`, `Cancelled`/`Missed`). |
| **Appointments** | `PATCH /api/v1/appointments/{id}/status` | Doctor / Facility Admin | Approves, rejects (with reason), or marks visit `Completed` / `Missed`. |
| **Appointments** | `PATCH /api/v1/appointments/{id}/reschedule` | Patient / Facility Admin | Moves `Confirmed` booking to a new slot and regenerates QR token. |
| **Appointments** | `PATCH /api/v1/appointments/{id}/cancel` | Patient / Facility Admin | Cancels booking within notice window, revokes QR, releases slot. |
| **QR & Check-In** | `POST /api/v1/qr/verify` | Check-In Staff / Doctor / Facility Admin | Verifies HMAC-SHA256 QR payload and live appointment state. |
| **QR & Check-In** | `POST /api/v1/check-ins` | Check-In Staff / Doctor / Facility Admin | Marks QR `USED`, records check-in (`QR_SCAN` or `MANUAL_FALLBACK`), sets `Checked-In`. |
| **Sync** | `POST /api/v1/sync/push` & `GET /api/v1/sync/pull` | Authenticated | Idempotent FIFO offline queue ingestion and delta state pull. |
| **Reports** | `GET /api/v1/reports/facility/{id}/summary` | Facility Admin | Aggregated booking, attendance, and no-show metrics. |
| **Reports** | `GET /api/v1/reports/facility/{id}/export?format=csv\|pdf` | Facility Admin | Exports operational summary report and logs to `audit_logs`. |
| **Admin** | `PATCH /api/v1/admin/facilities/{id}/verify` | System Admin | Verifies, activates, or suspends a facility. |

---

## 6. Business Rules & System Constraints

### 6.1 Business Rules (`BR-001` – `BR-010`)
* **BR-001:** Strict role and facility-scope authorization on all endpoints.
* **BR-002:** Only `VERIFIED` facilities appear in patient discovery.
* **BR-003:** Patients cannot book non-`AVAILABLE` or past slots.
* **BR-004:** Doctors cannot hold conflicting active bookings for the same slot.
* **BR-005:** Approval/confirmation strictly follows facility policy (`MANUAL` vs. `AUTO_CONFIRM`).
* **BR-006:** Cancellations/reschedules must obey configured notice windows.
* **BR-007:** Only `Confirmed` appointments may be checked in.
* **BR-008:** QR validation is strictly backend-authoritative (no offline check-in).
* **BR-009:** Patient data is strictly confidential to authorized actors; `phone_e164` uniquely identifies each patient record, while `email` is verified via Brevo OTP before account activation.
* **BR-010:** Offline drafts are never treated as confirmed server bookings.

### 6.2 System Constraints (`SC-001` – `SC-005`)
* **SC-001:** Flutter (Dart) + Material 3 + BLoC targeting Android API 26+ (cross-platform compatible with iOS 14+).
* **SC-002:** Node.js (Express.js / NestJS) + PostgreSQL backend; SQLite local store; Brevo API for transactional email OTP.
* **SC-003:** Payments, EMR, e-prescriptions, and telemedicine excluded in v1.1.
* **SC-004:** UTC storage in DB; EAT (UTC+3) & Ethiopian Calendar in UI only.
* **SC-005:** No unverified integrations with hospital ERPs or government systems.

---

## 7. Open Questions & Resolution Status

* **OQ-01 (OTP Gateway — RESOLVED in v1.1):** Account activation and password-reset OTPs use **Brevo Transactional Email API** (free tier) with mandatory unique `email`, while `phone_e164` remains the unique patient identifier. `OtpProvider` is abstracted for future AfroMessage SMS integration.
* **OQ-02 (Check-In Grace Period):** Confirm whether the auto-`Missed` threshold (e.g., 30 minutes past slot start) is global or configurable per facility.
* **OQ-03 (No-Show Policy):** Clarify whether repeated `Missed` visits trigger a temporary booking cooldown or remain informational.
* **OQ-04 (Facility Verification Evidence):** Specify required documentary proof (e.g., Regional Health Bureau license number) during onboarding.
