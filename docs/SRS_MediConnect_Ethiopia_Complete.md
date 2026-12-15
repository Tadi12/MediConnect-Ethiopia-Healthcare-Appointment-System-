# Software Requirements Specification (SRS)
## MediConnect Ethiopia – Healthcare Appointment System

**Document ID:** MCE-SRS-2026-001  
**Version:** 1.2 (Complete Merged Baseline)  
**Date:** December 6, 2026  
**Target Program:** 4th-Year B.Sc. in Software Engineering (Mobile Application Development Project)  
**Standard Compliance:** IEEE Std 830-1998 / ISO/IEC/IEEE 29148:2018  
**Status:** Complete Merged Specification (Reconciling *2nd SRS.pdf* + *SRS - MediConnect Ethiopia Healthcare Appointment System.pdf* + Brevo Email OTP & Windows Dev Environment)

---

### Document Control & Revision History

| Attribute | Details |
| :--- | :--- |
| **Project Title** | MediConnect Ethiopia – Healthcare Appointment System |
| **Document ID** | MCE-SRS-2026-001 |
| **Version** | 1.2 (Complete Merged) |
| **Date** | December 6, 2026 |
| **Student Name(s)** | [Insert Student Name(s)] |
| **Student ID(s)** | [Insert Student ID(s)] |
| **Department** | Software Engineering / Computer Science |
| **University** | [Insert University Name], Ethiopia |
| **Advisor** | [Insert Advisor Name] |

| Version | Date | Author(s) | Description of Changes |
| :--- | :--- | :--- | :--- |
| 0.1 | Nov 15, 2026 | [Author Name] | Initial outline, scope definition, and actor identification. |
| 0.5 | Nov 25, 2026 | [Author Name] | Added functional/non-functional requirements, database schema, and Ethiopian context. |
| 1.0 | Dec 4, 2026 | [Author Name] | Completed both baseline v1.0 SRS drafts (43-page diagram/FR baseline & 21-page OpenAPI/SQL baseline). |
| 1.1 | Dec 6, 2026 | [Author Name] | Updated auth to use unique Ethiopian `phone_e164` for patient identification, mandatory `email` for login, Brevo Email OTP, and Windows PC dev environment. |
| **1.2** | **Dec 6, 2026** | **[Author Name]** | **Full lossless merge of both v1.0 SRS documents with v1.1 updates—retaining all FRs, NFRs, external interfaces, 16 DB entities + DDLs, OpenAPI endpoints, 15 system models, RTM, open questions, and appendices.** |

---

## 1. Introduction

### 1.1 Purpose
This Software Requirements Specification (SRS) establishes the foundational technical agreement and authoritative baseline for the development of **MediConnect Ethiopia – Healthcare Appointment System**. Prepared in compliance with **IEEE Std 29148-2018** and **IEEE Std 830-1998**, it serves as a binding contract between academic advisors, project evaluators, and the software engineering implementation team. It directly governs system architecture, relational database design, RESTful API construction, Flutter mobile development, offline synchronization, and automated software verification.

### 1.2 Document Conventions
* **Taxonomy Scheme:** Specific identifiers are assigned to all atomic specifications: `FR-XXX` for Functional Requirements, `NFR-XXX` for Non-Functional Requirements, `BR-XXX` for Business Rules, `SC-XXX` for System Constraints, `UC-XX` for Use Cases, `OQ-XX` for Open Questions, `UI-XX` for User Interface Requirements, and `EXT-XX` for External Interface Requirements.
* **Prioritization (MoSCoW Framework):** Must-Have (`Must` / `M`), Should-Have (`Should` / `S`), and Could-Have (`Could` / `C`).
* **Normative Language (RFC 2119):**
  * **Shall:** Denotes an absolute, mandatory architectural requirement.
  * **Should:** Denotes a strongly recommended design target with justifiable exceptions.
  * **May:** Denotes an entirely optional implementation detail.

### 1.3 Intended Audience and Reading Suggestions
* **Software Engineering Students / Development Team:** Focus systematically on Sections 2, 3, 4, 5, and 6 to guide BLoC state modeling, database normalization, transactional isolation, and OpenAPI endpoint mapping.
* **Academic Advisors & Institutional Evaluators:** Examine Sections 1, 2, 3, and 7 to evaluate compliance with undergraduate engineering rigor, requirement testability, and traceability.
* **Healthcare Facility Administrators & Clinical Staff:** Review Sections 2.3, 3.1 (Modules D–G & I), and Appendix A to validate clinical workflow logic, physical QR check-in flows, and reporting mechanisms.
* **Quality Assurance & Verification Engineers:** Use Sections 3, 7, and Appendix A to derive black-box validation suites, state-transition matrix tests, concurrency tests, and benchmark performance tests.

### 1.4 Scope
In Ethiopia's existing healthcare context, outpatients encounter significant friction due to reliance on physical registries, ad-hoc phone reservations, and early-morning walk-in queues. These manual mechanisms exacerbate facility congestion, heighten no-show rates, generate administrative overhead, and lead to poor resource distribution across public and private tiers.

**MediConnect Ethiopia** is an offline-capable, distributed mobile healthcare appointment platform backed by a centralized Node.js REST API and PostgreSQL database, connecting patients across Ethiopia with verified hospitals, referral centers, clinics, and licensed healthcare professionals.

#### In-Scope Capabilities
* User registration and authentication using **unique Ethiopian phone number (`phone_e164`)** to uniquely identify patients, **mandatory unique email** for login, and **Brevo transactional email OTP** for verification/recovery (with pluggable `OtpProvider` for future SMS).
* Role-Based Access Control (RBAC) across all user roles and profile management.
* Geolocation-aware and parameter-driven discovery, filtering, bookmarking, and map view of verified facilities and doctors, plus post-visit 1–5 star reviews.
* Doctor schedule & exception management, slot generation/calculation, and concurrency-safe double-booking prevention.
* Policy-driven appointment booking (`AUTO_CONFIRM` vs. `MANUAL` triage), approval/rejection, rescheduling, cancellation, auto-expiry of stale pending requests, and immutable history.
* HMAC-SHA256 signed QR code ("E-Ticket") generation, offline caching, and staff camera check-in (with authorized manual fallback).
* Localized push/in-app notifications and automated reminders (24h and 2h prior, English & Amharic), with optional SMS fallback hook in future production.
* Offline SQLite caching and conflict-aware FIFO synchronization (`sync_queue`) with Server-Wins resolution.
* Role-scoped operational dashboards, peak-demand analytics, CSV/PDF reports, and append-only audit logs.

#### Explicit Exclusions (Out of Scope v1.x)
* Online payments or mobile money gateways (e.g., Telebirr, CBE Birr).
* Full-scale Electronic Medical Records (EMR), clinical charting, or long-term patient histories.
* Synchronous teleconsultations (embedded live video/audio streaming or live medical chat).
* Direct electronic prescription fulfillment and point-of-sale pharmacy stock tracking.
* Automated health insurance claim adjudication and third-party reimbursement processing.
* AI symptom checking or automated clinical triage.
* Direct integration with third-party hospital ERPs or national registries.
* Paid SMS gateway billing in v1.2 (abstracted behind `OtpProvider` for future AfroMessage / Ethio Telecom integration).

### 1.5 Definitions, Acronyms, and Abbreviations

| Term / Acronym | Formal Definition |
| :--- | :--- |
| **ACID** | Atomicity, Consistency, Isolation, Durability — database transaction guarantees. |
| **API** | Application Programming Interface. |
| **ARB** | Application Resource Bundle (localization format used in Flutter for English/Amharic). |
| **BLoC** | Business Logic Component — reactive state management pattern decoupling presentation from business state in Flutter. |
| **Brevo** | Transactional email API service (formerly Sendinblue) used for free-tier OTP dispatch in v1.2. |
| **EAT / EC** | East Africa Time (`Africa/Addis_Ababa`, UTC+03:00) / Ethiopian Calendar (Ge'ez). |
| **FCM** | Firebase Cloud Messaging — asynchronous push notification delivery service. |
| **FR / NFR** | Functional Requirement / Non-Functional Requirement. |
| **HMAC-SHA256** | Hash-based Message Authentication Code used to cryptographically sign QR tokens. |
| **JWT** | JSON Web Token (RFC 7519) for stateless authentication. |
| **OTP** | One-Time Password (6-digit numeric verification code). |
| **QR Code** | Quick Response Code (two-dimensional matrix barcode). |
| **RBAC** | Role-Based Access Control. |
| **REST** | Representational State Transfer. |
| **SRS** | Software Requirements Specification. |
| **TLS** | Transport Layer Security (TLS 1.2 / 1.3). |
| **UUID** | Universally Unique Identifier (128-bit) used for primary keys and idempotency keys. |

### 1.6 References
1. IEEE. (2018). *ISO/IEC/IEEE 29148:2018 — Systems and software engineering — Life cycle processes — Requirements engineering*.
2. IEEE. (1998). *IEEE Std 830-1998 — Recommended Practice for Software Requirements Specifications*.
3. ISO/IEC. (2011). *ISO/IEC 25010:2011 — Software Quality Requirements and Evaluation (SQuaRE)*.
4. OWASP Foundation. (2023). *OWASP Mobile Application Security Verification Standard (MASVS) v2.0*.
5. W3C. (2018). *Web Content Accessibility Guidelines (WCAG) 2.1*.
6. Flutter Framework & Material 3 Technical Specifications.
7. OpenAPI Specification (OAS) Version 3.0.3.
8. IETF RFC 2119: *Key words for use in RFCs to Indicate Requirement Levels*.

---

## 2. Overall Description

### 2.1 Product Perspective
MediConnect Ethiopia operates as a self-contained, five-tier client-server mobile ecosystem:

```text
[ Presentation Tier: Flutter Material 3 App (Patients / Doctors / Admins / Check-In Staff) ]
                                           |
[ Local Persistence Tier: SQLite Cache & FIFO Sync Queue (Drift / sqflite) ]
                                           | (HTTPS / TLS 1.3 / JSON / Gzip)
[ Application Tier: Node.js (Express.js / NestJS) REST API Gateway (TypeScript) ]
                    |                                       |
[ Data Tier: PostgreSQL 15+ ]         [ External Tier: Brevo Email OTP, FCM, OpenStreetMap, (Future SMS) ]
```

1. **Presentation Tier (Mobile Client):** Cross-platform Flutter client (Android-first) implementing Material 3 design and BLoC state management, providing tailored interfaces based on assigned RBAC roles.
2. **Local Persistence Tier (Client-Side Storage):** Embedded SQLite 3 database functioning as an offline cache for facility/doctor directories, appointments, and signed QR payloads, paired with a transactional `sync_queue` for disconnected operations.
3. **Application Tier (Backend Service):** Node.js runtime (Express.js or NestJS in TypeScript) publishing an OpenAPI 3.0 / Swagger contract. Orchestrates RBAC filters, slot locking algorithms, HMAC signing, Brevo OTP dispatch, and transactional business rules.
4. **Data Tier (Relational Storage):** PostgreSQL 15+ instance guaranteeing ACID compliance, referential constraints, partial unique indexes, and row-level locking (`SELECT FOR UPDATE`) to eliminate double-booking race conditions.
5. **External Services Tier:** Brevo Transactional Email API for OTP verification and password reset, Firebase Cloud Messaging (FCM) for push alerts, OpenStreetMap for map tiles/geospatial display, and an abstracted SMS hook (AfroMessage / Ethio Telecom) for future production fallback.

### 2.2 Product Functions
* Multi-role onboarding with cryptographic credential storage, unique Ethiopian phone identification, and Brevo Email OTP verification.
* Search, filtering, geolocation distance sorting, and bookmarking for healthcare institutions, departments, and medical practitioners, plus post-visit ratings/reviews.
* Time-slot calculation and generation engine converting raw doctor schedules and `schedule_exceptions` into discrete, reservable intervals.
* Complete lifecycle management for appointments (`Pending`, `Approved`, `Confirmed`, `Rejected`, `Cancelled`, `Checked-In`, `Completed`, `Missed`/`No-Show`, `Expired`).
* Cryptographic generation and local SQLite caching of appointment passes ("E-Tickets") featuring HMAC-SHA256 signatures, with backend-authoritative camera scanning at clinic reception.
* Asynchronous dispatch of localized transactional notifications (FCM + In-App Inbox) and automated pre-visit reminders (24h and 2h prior).
* Two-way, conflict-aware background synchronization with a deterministic **Server-Wins** resolution policy and UUID idempotency keys.
* Administrative dashboards, peak-demand analytics, CSV/PDF exports, and append-only audit logs.

### 2.3 User Classes and Characteristics

| User Class | Primary Responsibilities | Access Scope | Technical Proficiency | Frequency of Use |
| :--- | :--- | :--- | :--- | :--- |
| **Patient** | Registers with unique phone + email, verifies via Brevo OTP, searches verified facilities/doctors, books/manages appointments, displays QR codes, views history offline, submits reviews. | Own profile, bookings & reviews; public verified directories. | Low to Moderate | Intermittent / As-needed |
| **Doctor** | Manages profile, weekly schedules & exceptions (per policy), approves/rejects requests, inspects daily queues, marks visits completed or missed, scans QR codes if permitted. | Own profile, schedules, and assigned visits. | Moderate | Daily regular usage |
| **Hospital / Clinic Admin** | Manages facility info, departments, doctors, policies, schedules, approvals, bulk exception rescheduling, and facility CSV/PDF reports. | Strictly scoped to assigned facility. | Moderate to High | Continuous operational usage |
| **Facility Check-In Staff** | *(Justified Auxiliary Role; may be combined with Receptionist permissions)* Front-desk personnel scanning patient QR codes, handling manual fallback check-ins, and viewing the daily confirmed queue. | Daily confirmed queue & check-in for assigned facility. | Moderate to High | Continuous operational usage |
| **System Administrator** | Verifies, activates, or suspends facilities; manages platform users, roles, and medical specializations; monitors audit logs and system-wide health/reports. | Platform-wide governance. | High (Expert) | Periodic administrative usage |

### 2.4 Operating Environment & Ethiopian Context
* **Mobile Runtime:** Targets **Android 8.0 (API Level 26)+** through Android 15 (API 35) devices (minimum 2 GB RAM, >= 100 MB free storage), with cross-platform Flutter compatibility for **Apple iOS 14.0+**.
* **Development Server Environment:** **Windows 10/11 PC** running Node.js (LTS v20+), PostgreSQL 15+ (native Windows service or Docker Desktop), and Flutter SDK with Android Studio / Android Emulator or a physical USB-debugging Android device.
* **Production / Staging Server Environment:** **Linux (Ubuntu LTS 22.04+)** running Node.js (LTS v20+) behind an Nginx reverse proxy managing SSL/TLS 1.3 termination, with PostgreSQL 15+.
* **Network Architecture:** Designed to tolerate high-latency, low-bandwidth environments (cellular 2G/3G EDGE up to 4G/LTE/Wi-Fi) with comprehensive offline fallback states.
* **Ethiopian Identity, Locale & Calendar:**
  * Supports Ethiopian mobile number validation (`+2519XXXXXXXX`, `+2517XXXXXXXX`, `09...`, `07...` normalized to E.164 `+251...`) as the **unique patient identifier**.
  * Uses **mandatory unique `email`** for login and **Brevo Email OTP** for verification/recovery in v1.2, removing paid SMS gateway and local business-license hurdles during development/MVP.
  * Internal DB operations and API exchanges strictly use **UTC**; presentation layers convert timestamps to **East Africa Time (EAT, `Africa/Addis_Ababa`, UTC+03:00)** with an optional **Ethiopian Calendar (Ge'ez)** UI toggle.
  * Runtime **English & Amharic** localization via Flutter ARB files, structured to accommodate future additions of Afaan Oromo and Tigrigna.

### 2.5 Design & Implementation Constraints

| Component / Aspect | Selected Technology / Standard | Engineering Rationale |
| :--- | :--- | :--- |
| Mobile Framework | Flutter & Dart | Native ARM speed on entry-level Android phones; single codebase for Android/iOS; strong Ethiopic Unicode support. |
| UI Design System | Material 3 | Native ergonomics, Light/Dark themes, accessible contrast defaults, adaptive layouts. |
| State Management | BLoC (`flutter_bloc`) | Predictable unidirectional state transitions and superior unit testability for sync & booking lifecycles. |
| Local Database | SQLite 3 (`sqflite` / Drift) | Lightweight ACID embedded relational store for offline caches and `sync_queue`. |
| Backend Platform | Node.js + Express.js / NestJS (TypeScript) | Modular TypeScript architecture with asynchronous I/O and direct OpenAPI/Swagger integration. |
| Primary Database | PostgreSQL 15+ | Enterprise ACID compliance, strict foreign keys, row-level locks (`FOR UPDATE`), and partial unique indexes. |
| Authentication & OTP | JWT (Access + Refresh) + **Brevo Email API** | Stateless, bandwidth-efficient mobile auth + free-tier transactional email OTP (300/day). |
| Documentation & VCS | OpenAPI 3.0 (Swagger `/api/docs`) & Git/GitHub | Interactive REST contract and trunk/feature-branch workflow with peer reviews. |

### 2.6 User Documentation
* Interactive multi-step in-app bilingual onboarding guide (English/Amharic) at initial patient launch.
* Facility Staff Operational Manual (PDF) covering roster configuration and receptionist QR intake procedures.
* System Admin Guide (PDF) and live **OpenAPI 3.0 Swagger UI** deployed at `/api/docs`.

### 2.7 Assumptions and Dependencies
* User devices possess at least 100 MB free internal storage and functioning cameras (mandatory for check-in staff; optional for patients).
* Authoritative timestamps rely on the backend server clock (UTC).
* Real-time slot confirmation and QR verification require network connectivity.
* Downstream services (**Brevo**, **FCM**, **OpenStreetMap**) maintain sufficient operational availability; in-app notification inbox acts as fallback when FCM delivery is delayed.

---

## 3. Specific Requirements

### 3.1 Functional Requirements (Modules A–J)

#### Module A: User Authentication, Identity & Account Management
* **FR-001 (Must):** Allow Patient registration with **full name**, **unique valid Ethiopian phone number** (`+2519...` / `+2517...` / `09...` / `07...` normalized to E.164), **mandatory unique email address**, **password** meeting complexity rules, DOB, and gender.
* **FR-002 (Must):** Validate uniqueness of both normalized E.164 `phone_e164` and `email` during registration (returning HTTP `409 Conflict` on duplicate).
* **FR-003 (Must):** Upon registration, generate a 6-digit numeric OTP (valid for **5–10 minutes**, hashed at rest) and dispatch it to the user's **email via Brevo Transactional Email API** to verify email ownership and activate the account (`is_email_verified = true`).
* **FR-004 (Must):** Support OTP resend with rate-limiting/cooldown (minimum 60 seconds) and max 5 verification attempts per OTP.
* **FR-005 (Must):** Authenticate all user roles via **email and password** (and optionally allow `phone_e164` + password), issuing JWT access and refresh tokens. Require `is_email_verified = true` before issuing active session tokens.
* **FR-006 (Must):** Support secure logout by revoking the active refresh token on the backend and clearing local secure storage.
* **FR-007 (Must):** Provide password recovery and reset via time-limited (max 10 min) 6-digit OTP sent to the user's verified email via **Brevo**.
* **FR-008 (Must):** Enforce Role-Based Access Control (RBAC) across all roles on every protected API endpoint (returning HTTP `403 Forbidden` on violation).
* **FR-009 (Must):** Allow users to update permitted profile fields (full name, language preference English/Amharic, calendar preference Gregorian/Ethiopian) without self-modifying roles or verification flags.
* **FR-010 (Must):** Abstract OTP delivery behind an `OtpProvider` interface (`BrevoEmailOtpProvider` active in v1.2; `AfroMessageSmsOtpProvider` / `MockOtpProvider` swappable via environment config).

#### Module B: Healthcare Facility Discovery
* **FR-011 (Must):** Display a paginated directory of active, System-Admin-verified hospitals, referral centers, and clinics.
* **FR-012 (Must):** Support case-insensitive search of facilities by name, city, sub-city, or regional state.
* **FR-013 (Must):** Allow filtering facilities by facility type/institution tier, medical specialization, consultation fee range (ETB), target date, and available departments.
* **FR-014 (Must):** Display facility profile views: verification badge, physical address, phone, operating hours, clinical departments, approval policy, aggregate review ratings, and affiliated doctors.
* **FR-015 (Should):** Display verified healthcare facilities as interactive map pins using stored coordinates (OpenStreetMap).
* **FR-016 (Could):** Compute and display approximate distance from Patient location and sort by proximity when GPS permission is granted.
* **FR-017 (Should):** Allow Patients to bookmark facilities and doctors, and allow authenticated Patients to submit a 1-to-5 star rating and text review after a `Completed` appointment.

#### Module C: Doctor Discovery & Management
* **FR-018 (Must):** Allow Patients to browse and search active doctors by full name.
* **FR-019 (Must):** Allow filtering doctors by specialization, affiliated facility, consultation fee, and next available date.
* **FR-020 (Must):** Display doctor profiles: qualifications, specialties, facility/department, spoken languages, consultation fee (ETB), and schedules.
* **FR-021 (Must):** Allow Hospital/Clinic Administrators to create, update, assign, or deactivate affiliated doctors.
* **FR-022 (Should):** Allow Doctors to update permitted biographical details subject to facility policy.

#### Module D: Appointment Slot & Schedule Management
* **FR-023 (Must):** Allow Doctors (if permitted) and Facility Admins to define recurring weekly working templates specifying days, consultation hours, lunch breaks, and slot durations (15, 20, or 30 minutes).
* **FR-024 (Must):** Allow Doctors and Facility Admins to log schedule exceptions (leaves, holidays, medical emergencies); if exceptions conflict with existing bookings, provide workflows for bulk rescheduling or cancellation accompanied by automated patient alerts.
* **FR-025 (Must):** Automatically generate/compute real-time available consultation slots based on base schedules, slot durations, existing bookings, and approved exceptions, preventing overlapping schedules for a doctor.
* **FR-026 (Must):** Display real-time available slots before booking, rendered in Gregorian or Ethiopian Calendar (EAT).
* **FR-027 (Must):** Enforce atomic DB row locking (`SELECT FOR UPDATE`) and partial unique indexes to prevent concurrent double booking.
* **FR-028 (Must):** Automatically update slot status (`AVAILABLE`, `RESERVED`, `BOOKED`, `BLOCKED`) on lifecycle changes.
* **FR-029 (Must):** Allow Facility Admins to configure approval policy (`MANUAL` vs. `AUTO_CONFIRM`) and cancellation/reschedule cutoff windows (default: 2 hours prior).

#### Module E: Appointment Booking & Management
* **FR-030 (Must):** Allow Patients to request an appointment by selecting facility, doctor, target date, available slot, visit classification (`Initial` or `Follow-Up`), and optional clinical reason note.
* **FR-031 (Must):** Record submitted requests as `Pending` (Manual policy) or `Confirmed` (Auto-Confirm policy); never confirm offline.
* **FR-032 (Must):** Allow authorized Doctors or Facility Admins to Approve or Reject (with mandatory reason) `Pending` requests.
* **FR-033 (Must):** Persist appointment states across the lifecycle: `Pending`, `Approved`, `Confirmed`, `Rejected`, `Cancelled`, `Checked-In`, `Completed`, `Missed` (plus `Expired` via scheduled background task when unapproved `Pending` requests exceed their review window, e.g., 24h from creation or 2h prior to slot).
* **FR-034 (Must):** Allow Patients to cancel within the facility notice window (default: 2 hours prior), releasing the slot back to `AVAILABLE`.
* **FR-035 (Must):** Allow Patients to reschedule to a new available slot per policy, atomically releasing the old slot and regenerating the QR pass.
* **FR-036 (Must):** Allow Doctors/Admins to mark `Checked-In` visits `Completed` or expired `Confirmed` visits `Missed` (No-Show).
* **FR-037 (Must):** Maintain an immutable chronological appointment ledger (`Upcoming`, `Completed`, `Cancelled`/`Missed`) filterable by status and date range.
* **FR-038 (Should):** Prevent a Patient from holding two overlapping active appointments at the exact same time.

#### Module F: QR Code Appointment Verification & Check-In
* **FR-039 (Must):** Generate a unique, single-use HMAC-SHA256 signed QR payload (containing appointment reference code, patient ID, facility ID, expiry timestamp, and HMAC signature) whenever an appointment moves to `Confirmed`.
* **FR-040 (Must):** Render the QR code ("E-Ticket") on the Patient appointment detail screen and cache it in local SQLite for offline display.
* **FR-041 (Must):** Provide authorized Check-In Staff, Doctors, and Facility Admins with an in-app camera QR scanner (no images saved to device gallery).
* **FR-042 (Must):** Verify scanned QR payload strictly on the backend: HMAC-SHA256 signature, facility & date alignment, `Confirmed` state, expiry, and unused status.
* **FR-043 (Must):** Mark valid QR record as `USED` with staff ID and server timestamp, returning the verified booking summary.
* **FR-044 (Must):** Reject forged, wrong-facility, expired, cancelled, or reused QR codes and log the attempt to `audit_logs`.
* **FR-045 (Must):** Immediately revoke active QR tokens if a `Confirmed` appointment is cancelled or rescheduled.
* **FR-046 (Must):** Allow Check-In Staff to check in Patients after valid QR scan (or authorized manual fallback using reference code / patient `phone_e164`), recording `check_in_records` with staff ID, method, and server timestamp, and transitioning status to `Checked-In`.
* **FR-047 (Must):** Strictly prohibit check-in for any appointment not currently in `Confirmed` status.
* **FR-048 (Must):** Allow Doctors and Facility Staff to view the real-time daily check-in queue and timestamps.

#### Module G: Notifications & Reminders
* **FR-049 (Must):** Notify Patients via FCM Push and In-App Inbox on submission, approval, confirmation, rejection, cancellation, reschedule, expiry, and check-in.
* **FR-050 (Must):** Notify Doctors and Facility Admins of new `Pending` requests and Patient cancellations.
* **FR-051 (Must):** Run scheduled background tasks to dispatch automated pre-appointment reminders at 24-hour and 2-hour intervals prior to confirmed appointment times (`Africa/Addis_Ababa`).
* **FR-052 (Must):** Deliver notifications localized in English or Amharic, and maintain an in-app Notification Center tracking read/unread alerts and user channel preferences.
* **FR-053 (Should):** Track delivery status and retry failed push dispatches up to 3 times with exponential backoff (with Email/SMS fallback hook for critical events when configured).

#### Module H: Offline Support & Synchronization
* **FR-054 (Must):** Cache synced facilities, doctors, user profiles, appointment history, and active confirmed QR codes in local SQLite.
* **FR-055 (Must):** Queue permitted offline actions (profile updates, bookmarks, read receipts, draft booking requests, cancellation requests) with UUID idempotency keys in `sync_queue`.
* **FR-056 (Must):** Prohibit confirming offline appointment drafts locally; confirmation comes solely from the backend.
* **FR-057 (Must):** Automatically trigger background sync on reconnect (plus manual "Sync Now") to push queued items FIFO and pull delta updates.
* **FR-058 (Must):** Use server-side idempotency keys to guarantee zero duplicate appointments during sync retries.
* **FR-059 (Must):** Apply server-authoritative (**Server-Wins**) conflict resolution and display clear conflict explanations to users.
* **FR-060 (Must):** Display a persistent offline/connectivity/sync status badge and last-synced timestamp in the mobile UI.

#### Module I: Administration, Analytics & Reporting
* **FR-061 (Must):** Allow System Admins to register, verify, activate, or suspend facilities and assign Facility Admins.
* **FR-062 (Must):** Allow System Admins to manage platform user accounts, roles, medical specializations, and account deactivations.
* **FR-063 (Must):** Allow Facility Admins to manage their departments, specializations, staff, and schedules.
* **FR-064 (Must):** Provide role-scoped operational dashboards showing total bookings, approval rates, check-in percentages, no-show rates, and cancellation distributions filtered by date, department, or doctor.
* **FR-065 (Should):** Analyze booking distribution to identify peak demand hours and popular specialties to assist institutional resource allocation, and provide System Admins with platform-wide metrics (active users, geographic coverage, monthly volumes, service health).
* **FR-066 (Should):** Allow authorized Admins to generate and export summary reports in **CSV** and **PDF** formats by date range.
* **FR-067 (Must):** Restrict sensitive reports and audit logs by role and log every export event in `audit_logs`.

---

### 3.2 External Interface Requirements

* **3.2.1 User Interfaces:**
  * Material 3 design tokens, standardized elevation, typography, persistent bottom navigation bars for primary routes, and Light/Dark theme support.
  * On-the-fly English/Amharic switcher (Flutter ARB files without app restart) and Gregorian/Ethiopian Calendar toggle.
  * Minimum `48x48 dp` touch targets, WCAG 2.1 AA contrast ratios, clear color-coded status badges, and offline status banner across 5.0-inch smartphones to tablets.
* **3.2.2 Hardware Interfaces:**
  * Android CameraX / mobile camera sensor for staff QR scanning (no images saved to gallery).
  * Optional GPS / Location module for patient facility distance sorting.
  * Non-volatile flash storage (SQLite) and platform secure storage (**Android Keystore / EncryptedSharedPreferences**; **iOS Keychain Services**) for encrypted token retention.
* **3.2.3 Software Interfaces:**

| Interface Name | Integration Mechanism | Functional Responsibility |
| :--- | :--- | :--- |
| **PostgreSQL 15+** | Relational Driver / ORM (Prisma / TypeORM / pg) | Primary ACID transactional storage for entities, slots, bookings, and audit logs. |
| **SQLite 3 (Mobile)** | Native Dart Interface (`sqflite` / Drift) | Client-side cache for offline directory browsing, QR pass display, and `sync_queue`. |
| **Brevo Email API** | HTTPS REST v3 (`api.brevo.com/v3/smtp/email`) | Free-tier transactional email dispatch for 6-digit OTP verification and password reset. |
| **Firebase Cloud Messaging** | FCM REST v1 API / Flutter FCM Plugin | Asynchronous push notification pipeline for lifecycle and reminder alerts. |
| **Geospatial Services** | OpenStreetMap (`flutter_map`) | Displays facility map pins and coordinates routing/discovery. |
| **OpenAPI Documentation** | Swagger UI Engine (`/api/docs`) | Live, interactive OpenAPI 3.0 API documentation from backend route definitions. |

* **3.2.4 Communications Interfaces:**
  * Mandatory HTTPS (HTTP/1.1 or HTTP/2 over **TLS 1.2/1.3**) with UTF-8 JSON payloads and Gzip/Brotli response compression.
  * Protected endpoints require `Authorization: Bearer <JWT_ACCESS_TOKEN>`.
  * All API endpoints versioned under `/api/v1/`, with pagination (default 20 items/page) and bounded exponential retry on idempotent sync endpoints.

---

### 3.3 Non-Functional Requirements

| ID | Category | Measurable Requirement & Acceptance Criteria |
| :--- | :--- | :--- |
| **NFR-001** | Performance | 95% of standard read requests (search, slots) respond within **500–800 ms** under 100–500 concurrent connections. |
| **NFR-002** | Performance | 95% of write requests (booking, QR verify, check-in) complete within **500–1,200 ms** (target < 500 ms standard; <= 1,200 ms peak). |
| **NFR-003** | Performance | Camera capture, client payload parsing, and backend QR check-in validation complete within **1,500 ms** on 3G/4G connections. |
| **NFR-004** | Performance | Flutter Android app cold-starts to interactive home screen within **3.0 seconds** on mid-range Android hardware (octa-core, 4 GB RAM). |
| **NFR-005** | Network Efficiency | Paginated JSON list payloads (20 items) shall not exceed **50 KB compressed** (Gzip/Brotli) for 3G efficiency. |
| **NFR-006** | Security | Passwords and OTPs salted and hashed with **Argon2id** or **bcrypt (cost >= 12)**; zero plaintext storage or logging. |
| **NFR-007** | Security | JWT access tokens expire in **15 min** (max 30 min); refresh tokens rotate and expire in **14 days** (7–30 day configurable, revoked on logout) and are stored in Android Keystore / EncryptedSharedPreferences / iOS Keychain. |
| **NFR-008** | Security | Auth & OTP endpoints rate-limited to **max 5 failed attempts per 15 minutes** per account/IP; backend enforces prepared SQL statements, strict input validation, and Helmet security headers. |
| **NFR-009** | Security | QR payloads signed with **HMAC-SHA256 (256-bit server secret)**; 100% of tampered/forged payloads rejected. |
| **NFR-010** | Authorization & Audit | **0% unauthorized cross-facility data access** verified via automated RBAC security tests; critical admin and state changes recorded in append-only `audit_logs`. |
| **NFR-011** | Data Integrity | **0 double bookings** under 20+ simultaneous booking requests targeting the same `doctor_id` / `slot_id`, enforced by PostgreSQL `SELECT FOR UPDATE` and partial unique indexes. |
| **NFR-012** | Availability | Backend API and PostgreSQL achieve **>= 99.0%–99.5% availability** during clinic hours (06:00–21:00 EAT) outside planned off-peak maintenance. |
| **NFR-013** | Backup & Recovery | Automated daily PostgreSQL backups with **30-day retention**, targeting **RPO = 24 hours** and **RTO = 4 hours**. |
| **NFR-014** | Offline & Graceful Degradation | **100% of previously synced appointments and QR codes** remain viewable in Airplane Mode; network timeouts never crash the app (BLoC handles exceptions gracefully with retry prompts). |
| **NFR-015** | Sync Reliability | **0% duplicate appointment creation** across repeated/interrupted offline sync submissions via UUID idempotency keys. |
| **NFR-016** | Usability | First-time Patients complete registration, facility search, and booking request in **<= 5 taps (booking) / <= 90s–3 min** without external instruction; all errors are translated and actionable. |
| **NFR-017** | Accessibility | **WCAG 2.1 AA** contrast (>= 4.5:1), >= 48x48 dp touch targets, and support up to **130% Android font scaling** without overflow. |
| **NFR-018** | Maintainability | Clean Architecture (Presentation/BLoC, Domain, Data) on mobile & Controller-Service-Repository on backend with **>= 70% unit/integration test coverage** on core booking/QR/sync/auth logic; live OpenAPI 3.0 docs & PR-reviewed Git workflow. |
| **NFR-019** | Scalability & Compatibility | Supports **5,000 users, 100 facilities, and 1,000 daily appointments** without redesign; runs cleanly on Android 8.0 (API 26) through Android 15 (API 35) with >= 2 GB RAM. |
| **NFR-020** | Data Privacy | Mandatory TLS 1.2/1.3 in transit, local secret encryption, and strict API PII minimization. |

---

## 4. Database Requirements (16 PostgreSQL Entities + SQLite Sync)

### 4.1 Core PostgreSQL Entities

| # | Entity | PK / Key FKs | Key Attributes & Integrity Constraints |
| :--- | :--- | :--- | :--- |
| 1 | **`users`** | PK: `user_id` (UUID) | `phone_e164` (**NOT NULL, UK** — unique patient/user key), `email` (**NOT NULL, UK** — login & Brevo OTP target), `password_hash`, `role` (ENUM), `preferred_lang`, `calendar_pref`, `is_email_verified` (BOOL), `is_phone_verified` (BOOL), `is_active`, `created_at` |
| 2 | **`email_otps`** | PK: `otp_id` (UUID) \| FK: `user_id` | `otp_hash`, `purpose` (`REGISTER` \| `PASSWORD_RESET`), `expires_at` (`TIMESTAMPTZ`), `attempts` (INT), `used_at` (`TIMESTAMPTZ`, nullable) |
| 3 | **`patients`** | PK: `patient_id` (UUID) \| FK: `user_id` | `full_name`, `date_of_birth`, `gender`, `address`, `emergency_contact`. 1:1 with `users`. |
| 4 | **`healthcare_facilities`** | PK: `facility_id` (UUID) \| FK: `verified_by` | `name`, `facility_type`, `city`, `sub_city`, `address`, `lat`/`lng`, `approval_policy` (`MANUAL`/`AUTO_CONFIRM`), `cancel_window_hours`, `verification_status`, `average_rating`, `is_active` |
| 5 | **`departments`** | PK: `department_id` (UUID) \| FK: `facility_id` | `name`, `description`, `is_active`. Unique `(facility_id, name)`. |
| 6 | **`specializations`** | PK: `specialization_id` (UUID) | `name_en` (UK), `name_am`, `description`. Bilingual lookup catalog. |
| 7 | **`doctors`** | PK: `doctor_id` (UUID) \| FK: `user_id`, `facility_id`, `department_id`, `specialization_id` | `full_name`, `qualification`, `license_number` (UK), `consultation_fee_etb`, `bio`, `spoken_languages`, `is_active` |
| 8 | **`doctor_schedules`** | PK: `schedule_id` (UUID) \| FK: `doctor_id`, `facility_id` | `day_of_week` (0–6) / `schedule_date`, `start_time`, `end_time`, `break_start`, `break_end`, `slot_duration_min`, `max_patients`, `is_active`. Non-overlapping check. |
| 9 | **`schedule_exceptions`** | PK: `exception_id` (UUID) \| FK: `doctor_id` | `exception_date`, `is_available`, `custom_start_time`, `custom_end_time`, `reason` |
| 10 | **`appointment_slots`** | PK: `slot_id` (UUID) \| FK: `schedule_id`, `doctor_id` | `slot_start_utc`, `slot_end_utc` (`TIMESTAMPTZ`), `status` (`AVAILABLE`/`RESERVED`/`BOOKED`/`BLOCKED`), `version`. Unique `(doctor_id, slot_start_utc)`. |
| 11 | **`appointments`** | PK: `appointment_id` (UUID) \| FK: `patient_id`, `doctor_id`, `facility_id`, `slot_id` | `reference_code` (UK), `idempotency_key` (UK), `appointment_date`, `start_time`, `end_time`, `visit_type`, `reason_for_visit`, `status` (ENUM), `qr_token_hash` |
| 12 | **`qr_verification_records`** | PK: `qr_id` (UUID) \| FK: `appointment_id`, `verified_by` | `token_hash` (UK), `signature_hmac`, `status` (`ACTIVE`/`USED`/`REVOKED`/`EXPIRED`), `expires_at` |
| 13 | **`check_in_records`** | PK: `check_in_id` (UUID) \| FK: `appointment_id` (UK), `facility_id`, `staff_id` | `check_in_method` (`QR_SCAN`/`MANUAL_FALLBACK`), `checked_in_at` (`TIMESTAMPTZ`). 1:1 with `appointments`. |
| 14 | **`notifications`** | PK: `notification_id` (UUID) \| FK: `recipient_user_id`, `appointment_id` | `title_en`/`am`, `body_en`/`am`, `channel` (`FCM`/`IN_APP`/`EMAIL`/`SMS`), `delivery_status`, `retry_count`, `is_read`, `sent_at` |
| 15 | **`reviews`** | PK: `review_id` (UUID) \| FK: `appointment_id` (UK), `patient_id`, `facility_id`, `doctor_id` | `rating` (1–5), `comment`, `created_at` |
| 16 | **`audit_logs`** | PK: `log_id` (UUID) \| FK: `actor_user_id` | `action`, `entity_type`, `entity_id`, `metadata` (JSONB), `ip_address`, `created_at`. Append-only. |

### 4.2 Key Data Integrity Constraints & DDLs
* **Double-Booking Prevention Constraint:**
  ```sql
  CREATE UNIQUE INDEX idx_unique_active_slot
  ON appointments (doctor_id, slot_id)
  WHERE status IN ('Pending', 'Approved', 'Confirmed', 'Checked-In');
  ```
  *(Prevents duplicate bookings for active slots while allowing cancelled, rejected, expired, or missed slots to be re-booked without violating historical integrity.)*
* **Referential Integrity & Soft Deletes:** Critical foreign key relationships use soft-delete flags (`is_active` or `deleted_at`) rather than cascade deletions (`ON DELETE RESTRICT`) to preserve historical audit trails and health records.
* **Client-Side SQLite Sync Schema:**
  ```sql
  CREATE TABLE sync_queue (
    id TEXT PRIMARY KEY,          -- UUID idempotency key
    action_type TEXT NOT NULL,
    payload_json TEXT NOT NULL,
    status TEXT NOT NULL,         -- PENDING_SYNC, APPLIED, CONFLICT, FAILED
    retry_count INTEGER DEFAULT 0,
    created_at INTEGER NOT NULL
  );
  ```

---

## 5. Business Rules, System Constraints & API Contract

### 5.1 Business Rules (`BR-001` – `BR-010`)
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

### 5.2 System Constraints (`SC-001` – `SC-005`)
* **SC-001:** Flutter (Dart) + Material 3 + BLoC targeting Android API 26+ (cross-platform compatible with iOS 14+).
* **SC-002:** Node.js (Express.js / NestJS) + PostgreSQL backend (developed on Windows 10/11 PC; deployed on Ubuntu LTS 22.04+); SQLite local store; Brevo API for email OTP.
* **SC-003:** Payments, EMR, e-prescriptions, insurance adjudication, and telemedicine excluded in v1.2.
* **SC-004:** UTC storage in DB; EAT (UTC+3) & Ethiopian Calendar in UI only.
* **SC-005:** No unverified integrations with hospital ERPs or government systems.

### 5.3 OpenAPI `/api/v1/` Key Endpoints

| Module | Method & Endpoint | Access Role | Description |
| :--- | :--- | :--- | :--- |
| **Auth** | `POST /api/v1/auth/register` | Public | Registers user with unique `phone_e164` & `email`, hashes password, dispatches 6-digit OTP via **Brevo**. |
| **Auth** | `POST /api/v1/auth/verify-otp` | Public | Validates `email` + 6-digit OTP and sets `is_email_verified = true`. |
| **Auth** | `POST /api/v1/auth/resend-otp` | Public | Re-dispatches Brevo email OTP (60s cooldown). |
| **Auth** | `POST /api/v1/auth/login` | Public | Authenticates via `email` (or `phone_e164`) + `password`; returns JWT access + refresh tokens. |
| **Auth** | `POST /api/v1/auth/forgot-password` | Public | Sends password-reset OTP to verified `email` via **Brevo**. |
| **Auth** | `POST /api/v1/auth/reset-password` | Public | Verifies Brevo OTP and updates `password_hash`. |
| **Auth** | `POST /api/v1/auth/refresh` | Authenticated | Exchanges valid refresh token for a new access token. |
| **Auth** | `POST /api/v1/auth/logout` | Authenticated | Revokes active refresh token on backend. |
| **Facilities** | `GET /api/v1/facilities` | Public / Auth | Paginated verified facilities filtered by location, specialty, fee, and type. |
| **Facilities** | `GET /api/v1/facilities/{id}` | Public / Auth | Retrieves comprehensive facility profile, departments, rosters, and reviews. |
| **Facilities** | `POST /api/v1/facilities` | Facility Admin | Submits a new healthcare facility application for System Admin review. |
| **Doctors & Schedules** | `GET /api/v1/doctors/{id}/slots?date=YYYY-MM-DD` | Authenticated | Generates real-time available booking slots for a doctor on a given date. |
| **Doctors & Schedules** | `PUT /api/v1/doctors/{id}/schedules` | Doctor / Facility Admin | Configures recurring weekly working schedules and slot durations. |
| **Doctors & Schedules** | `POST /api/v1/doctors/{id}/exceptions` | Doctor / Facility Admin | Creates holiday, leave, or emergency overrides and initiates conflict triage. |
| **Appointments** | `POST /api/v1/appointments` | Patient | Submits booking with `idempotency_key` inside isolated ACID transaction (`FOR UPDATE`). |
| **Appointments** | `GET /api/v1/appointments/my` | Patient / Doctor | Returns paginated history of upcoming, completed, and cancelled/missed visits. |
| **Appointments** | `PATCH /api/v1/appointments/{id}/status` | Doctor / Facility Admin | Updates appointment status (approvals, rejections, completion, missed). |
| **Appointments** | `PATCH /api/v1/appointments/{id}/reschedule` | Patient / Facility Admin | Moves `Confirmed` appointment to a new available slot and regenerates QR pass. |
| **Appointments** | `PATCH /api/v1/appointments/{id}/cancel` | Patient / Facility Admin | Cancels upcoming visit, revokes QR, and releases slot back to pool. |
| **QR & Check-In** | `POST /api/v1/qr/verify` | Check-In Staff / Doctor / Facility Admin | Validates HMAC-SHA256 QR payload and live appointment state. |
| **QR & Check-In** | `POST /api/v1/check-ins` | Check-In Staff / Doctor / Facility Admin | Marks QR `USED`, inserts `check_in_records` (`QR_SCAN` / `MANUAL_FALLBACK`), sets `Checked-In`. |
| **Sync** | `POST /api/v1/sync/push` & `GET /api/v1/sync/pull` | Authenticated | Ingests queued offline client actions FIFO and returns delta updates since `last_sync_utc`. |
| **Reports** | `GET /api/v1/reports/facility/{id}/summary` | Facility Admin | Returns aggregated appointment counts, attendance rates, and no-show metrics. |
| **Reports** | `GET /api/v1/reports/facility/{id}/export?format=pdf\|csv` | Facility Admin | Generates downloadable facility operational summaries in PDF or CSV formats. |
| **Admin** | `PATCH /api/v1/admin/facilities/{id}/verify` | System Admin | Verifies, approves, or suspends registered healthcare facilities. |

---

## 6. System Models & Detailed Use Cases

### 6.1 Detailed Use Case Descriptions (`UC-01` – `UC-13`)

| ID | Use Case & Actor(s) | Main Flow & Key Exception Handling |
| :--- | :--- | :--- |
| **UC-01** | **Register & Authenticate** (All Actors) | Validates Ethiopian phone (`+251...`), mandatory `email`, and password; hashes password (Argon2id/bcrypt); dispatches 6-digit OTP via Brevo; activates `is_email_verified`; issues JWT access/refresh tokens. Rejects duplicates with `409 Conflict`. |
| **UC-02** | **Discover Facilities & Doctors** (Patient) | Searches/filters verified facilities & doctors or views OpenStreetMap pins; caches results in SQLite for offline browsing. |
| **UC-03** | **Request Appointment** (Patient) | Locks slot row in PostgreSQL transaction with UUID `idempotency_key`; creates `Pending` or `Confirmed` booking per facility policy. Queues draft locally in `sync_queue` if offline. |
| **UC-04** | **Manage Bookings** (Patient) | Views history, cancels within notice window, or reschedules to a new available slot. |
| **UC-05** | **View QR Code & History** (Patient) | Displays cached HMAC-signed QR E-Ticket offline/online and browses historical ledger. |
| **UC-06** | **Offline View & Sync** (Patient / App) | Pushes FIFO `sync_queue` with idempotency keys on reconnect, applies Server-Wins conflict resolution, and pulls delta updates. |
| **UC-07** | **Manage Doctor Schedules & Slots** (Doctor / Facility Admin) | Configures departments, policies, non-overlapping weekly schedules, and `schedule_exceptions`, generating bookable slots. |
| **UC-08** | **Approve / Reject Appointments** (Doctor / Facility Admin) | Transitions `Pending` to `Confirmed` (generating HMAC-signed QR) or `Rejected` (mandatory reason, releasing slot) and notifies Patient. |
| **UC-09** | **Scan QR & Check-In Patient** (Check-In Staff / Doctor / Facility Admin) | Scans Patient QR, verifies HMAC signature, facility match, and `Confirmed` state on backend; marks QR `USED` and records arrival timestamp. |
| **UC-10** | **Mark Visit Completed / Missed** (Doctor / Facility Admin) | Marks `Checked-In` visit `Completed` (enabling patient review) or expired `Confirmed` visit `Missed`. |
| **UC-11** | **Manage Facility & Policies** (Facility Admin) | Updates clinic profile, approval mode (`MANUAL`/`AUTO_CONFIRM`), cancellation cutoff window, and staff rosters. |
| **UC-12** | **Verify Facilities & Platform** (System Admin) | Reviews facility applications, activates/suspends facilities, manages specializations and user roles. |
| **UC-13** | **Generate Reports & Audit Logs** (Facility Admin / System Admin) | Views operational dashboards, exports CSV/PDF reports, and inspects append-only `audit_logs`. |

### 6.2 Key System Diagrams (Preserved from *2nd SRS.pdf* Figures 4.1–4.15)

#### Figure 4.8: System Architecture Diagram
```mermaid
flowchart LR
  subgraph Client["Android / iOS Mobile Client (Flutter + Material 3)"]
    UI["Presentation Layer (EN/AM, GC/EC)"]
    BLoC["State Management (BLoC)"]
    HW["Device Hardware (Camera QR, GPS)"]
    SQLite[("Local SQLite DB (Cache & sync_queue)")]
    UI <--> BLoC
    BLoC <--> SQLite
    HW --> BLoC
  end

  subgraph Backend["Backend Server (Node.js + Express/NestJS + TypeScript)"]
    GW["REST API Gateway (HTTPS / TLS 1.3 + OpenAPI)"]
    Auth["Auth, RBAC & Brevo OTP Service"]
    Book["Booking & Schedule Service"]
    QR["QR Signing & Check-In Service"]
    Sync["Offline Sync Reconciliation Service"]
    Notif["Notification & Reminder Scheduler"]
    Rep["Reporting & Audit Service"]
    PG[("PostgreSQL 15+ (ACID, Row Locks, TIMESTAMPTZ)")]
    GW --> Auth & Book & QR & Sync & Rep
    Auth & Book & QR & Sync & Notif & Rep --> PG
  end

  subgraph External["External Services"]
    Brevo["Brevo Transactional Email API (OTP)"]
    FCM["Firebase Cloud Messaging (FCM)"]
    OSM["OpenStreetMap Tiles"]
  end

  BLoC <-->|"HTTPS / JSON (Gzip)"| GW
  Auth -->|"HTTPS REST"| Brevo
  Notif -->|"Push Payloads"| FCM
  FCM -.->|"Push"| Client
  UI <-->|"Map Tiles"| OSM
```

#### Figure 4.12: Appointment Lifecycle State Transition Diagram
```mermaid
stateDiagram-v2
  [*] --> Pending: Request Submitted (Manual Policy)
  [*] --> Confirmed: Request Submitted (Auto-Confirm)
  Pending --> Approved: Staff/Doctor Approves
  Approved --> Confirmed: Finalized & QR Generated
  Pending --> Confirmed: Direct Approve & Confirm
  Pending --> Rejected: Rejected (Slot Released)
  Pending --> Expired: Review Window Elapsed
  Pending --> Cancelled: Patient Cancels
  Confirmed --> Cancelled: Patient Cancels (QR Revoked)
  Confirmed --> CheckedIn: Valid QR Verified / Check-In
  Confirmed --> Missed: Slot Window Expired
  CheckedIn --> Completed: Visit Completed
  Rejected --> [*]
  Expired --> [*]
  Cancelled --> [*]
  Missed --> [*]
  Completed --> [*]
```

#### Figure 4.14: QR Code Verification Sequence Diagram
```mermaid
sequenceDiagram
  actor Staff as Check-In Staff (Camera Scanner)
  participant API as QR & Check-In Service
  participant DB as PostgreSQL

  Staff->>API: POST /api/v1/qr/verify (payload + Staff JWT)
  API->>API: Recompute & verify HMAC-SHA256 signature
  API->>DB: Query appointment & qr_verification_records
  alt Invalid Signature / Wrong Facility / Expired / Used / Not Confirmed
    API->>DB: Insert failed verification into audit_logs
    API-->>Staff: 400/403 Rejection + Specific Reason
  else Valid Confirmed Appointment & Active QR
    API-->>Staff: 200 OK + Patient & Appointment Summary
    Staff->>API: POST /api/v1/check-ins (appointment_id)
    API->>DB: Begin TX: Mark QR USED, Insert check_in_records, Set Checked-In
    API-->>Staff: 201 Created (Check-In Timestamp)
  end
```

#### Figure 4.15: Offline Synchronization Workflow
```mermaid
sequenceDiagram
  actor Patient
  participant App as Flutter App (BLoC)
  participant SQLite as Local SQLite DB
  participant Sync as Backend Sync Service
  participant PG as PostgreSQL

  Note over Patient,App: Device is Offline
  Patient->>App: Submit Booking Draft / Cancel Request
  App->>SQLite: Insert into sync_queue (UUID idempotency_key, PENDING_SYNC)
  App-->>Patient: Show Queued - Pending Sync (Not Confirmed)

  Note over App,PG: Internet Connectivity Restored
  App->>SQLite: Read PENDING_SYNC items in FIFO order
  App->>Sync: POST /api/v1/sync/push (batch with idempotency_keys)
  Sync->>PG: Check idempotency_key & validate live slot/policy state
  alt Valid & Not Previously Processed
    Sync->>PG: Commit operation atomically
    Sync-->>App: Item Result: APPLIED + server record
  else Duplicate Idempotency Key
    Sync-->>App: Item Result: ALREADY_APPLIED + original record
  else Conflict (e.g., Slot Booked While Offline)
    Sync-->>App: Item Result: CONFLICT + reason
  end
  App->>SQLite: Update local tables, clear APPLIED, flag CONFLICT
  App->>Sync: GET /api/v1/sync/pull?since=last_sync_utc
  Sync-->>App: Delta updates (appointments, statuses, QR tokens)
  App->>SQLite: Upsert delta updates & update last_sync_utc
  App-->>Patient: Update UI to Online (Alert if any Conflict)
```

*(Full visual UML Use Case, Activity Diagrams Fig 4.2–4.7, Level 0/1 DFDs Fig 4.9–4.10, ERD Fig 4.11, and Notification Dispatch Fig 4.13 are retained in [2nd SRS.pdf](file:///c:/Users/tadim/Desktop/mediconnect/v1%20SRS/2nd%20SRS.pdf).)*

---

## 7. Requirement Traceability Matrix (RTM), Verification & Open Questions

### 7.1 Requirement Traceability Matrix (RTM)

| FR Range | System Module | Use Cases | Linked Figures (*2nd SRS.pdf*) | Verification Method |
| :--- | :--- | :--- | :--- | :--- |
| FR-001 – FR-010 | A: Auth, Identity & Brevo OTP | UC-01 | Fig 4.1, 4.2, 4.8, 4.11 | Integration, Brevo OTP & Security Test |
| FR-011 – FR-022 | B–C: Facility & Doctor Discovery | UC-02, UC-07 | Fig 4.1, 4.3, 4.10, 4.11 | UI, Map & API Functional Test |
| FR-023 – FR-038 | D–E: Schedules & Booking | UC-03, UC-04, UC-07, UC-08, UC-10 | Fig 4.4, 4.5, 4.11, 4.12 | Concurrency (`FOR UPDATE`) & State Matrix Test |
| FR-039 – FR-048 | F: QR Verification & Check-In | UC-05, UC-09 | Fig 4.6, 4.11, 4.14 | HMAC Tamper & Camera E2E Test |
| FR-049 – FR-053 | G: Notifications & Reminders | UC-03, UC-04, UC-05 | Fig 4.8, 4.13 | Dispatch, Localization & Retry Test |
| FR-054 – FR-060 | H: Offline Support & Sync | UC-06 | Fig 4.7, 4.15 | Airplane Mode, Idempotency & Conflict Test |
| FR-061 – FR-067 | I: Administration & Reporting | UC-11, UC-12, UC-13 | Fig 4.1, 4.9, 4.10, 4.11 | RBAC Scope & CSV/PDF Export Test |

### 7.2 Open Questions & Resolution Status
* **OQ-01 (OTP Gateway — RESOLVED in v1.1/v1.2):** Account activation and password-reset OTPs use **Brevo Transactional Email API** (free tier) with mandatory unique `email`, while `phone_e164` remains the unique patient identifier. `OtpProvider` is abstracted for future AfroMessage SMS integration.
* **OQ-02 (Check-In Grace Period — RESOLVED):** The auto-`Missed` threshold is **configurable per facility** (`healthcare_facilities.missed_grace_minutes`, 0–1440, migration 016), following the existing per-facility policy precedent (`approval_policy`, `cancel_window_hours`). A `NULL` value falls back to the global `MISSED_GRACE_MINUTES` environment default (30 minutes), so unconfigured facilities keep today's behavior. The scheduler applies the per-facility value via SQL `COALESCE` and records the effective grace in each `APPOINTMENT_MISSED_AUTO` audit entry.
* **OQ-03 (No-Show Policy — RESOLVED):** Repeated `Missed` visits **trigger a temporary booking cooldown**, opt-in per facility (migration 016): `no_show_cooldown_threshold` (missed count) + `no_show_cooldown_window_hours` (look-back window; default 720h/30d when only a threshold is set). When a patient's missed count at that facility within the window reaches the threshold, new bookings at that facility are rejected with `403 NO_SHOW_COOLDOWN` including the date booking re-opens (oldest blocking miss + window). A `NULL` threshold leaves `Missed` informational (previous behavior). Recommended starting configuration: threshold 3 within 720 hours. The cooldown is scoped to the facility where the misses occurred and applies at booking creation only (existing appointments/reschedules are unaffected).
* **OQ-04 (Facility Verification Evidence):** Specify required documentary proof (e.g., Regional Health Bureau license number) during onboarding.

---

## 8. Appendices

### Appendix A: Appointment Lifecycle State Transitions

| Current State | Event / Trigger | Triggering Actor | Next State | System Side Effects |
| :--- | :--- | :--- | :--- | :--- |
| `[Initial]` | Submit booking (Auto-confirm facility) | Patient | `Confirmed` | Locks slot, creates HMAC QR pass, dispatches confirmation push/inbox. |
| `[Initial]` | Submit booking (Manual-approval facility) | Patient | `Pending` | Holds slot (`RESERVED`) and alerts facility staff of pending request. |
| `Pending` | Staff/Doctor approves request | Facility Admin / Doctor | `Confirmed` | Creates HMAC QR pass, configures 24h/2h reminder jobs, notifies patient. |
| `Pending` | Staff/Doctor rejects request | Facility Admin / Doctor | `Rejected` | Releases slot back to `AVAILABLE`, logs mandatory reason, alerts patient. |
| `Pending` | Approval timeout expires | System Scheduler | `Expired` | Releases temporary slot hold, logs expiration, notifies patient. |
| `Confirmed` | Cancellation requested prior to cutoff | Patient / Facility Admin | `Cancelled` | Releases slot, revokes QR token, deletes reminder jobs, alerts parties. |
| `Confirmed` | Reschedule requested to valid slot | Patient / Facility Admin | `Confirmed` | Releases old slot, locks new slot, regenerates QR pass, updates reminders. |
| `Confirmed` | Valid QR pass scanned at clinic | Check-In Staff / Doctor | `Checked-In` | Marks QR `USED`, records check-in timestamp, moves patient to active queue. |
| `Checked-In` | Consultation concluded | Doctor | `Completed` | Marks consultation complete and enables post-visit patient reviews. |
| `Confirmed` | Slot expires without check-in | Doctor / Scheduler | `Missed` | Updates patient attendance record and recalculates facility no-show metrics. |

### Appendix B: Technology Stack Alignment Summary
The selected stack aligns with the 4th-Year Software Engineering Recommended Flutter Technology Stack:
* **Presentation & UI:** Flutter & Dart + Material 3 (Light/Dark, EN/AM ARB localization, GC/EC toggle).
* **State & Local Persistence:** BLoC (`flutter_bloc`) + SQLite 3 (`sqflite`/Drift) with `sync_queue`.
* **Backend & Database:** Node.js (Express.js/NestJS TypeScript) + PostgreSQL 15+ (ACID, `SELECT FOR UPDATE`, partial unique index).
* **Security & Communications:** Stateless JWT (Keystore/Keychain), Brevo Email OTP (abstracted `OtpProvider`), FCM push, and HMAC-SHA256 QR E-Tickets.
