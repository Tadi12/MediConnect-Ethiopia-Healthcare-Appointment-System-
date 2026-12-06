# MediConnect Ethiopia — Development & Deployment Guide

## 1. Local Development Setup (Windows 10/11 PC)

### Prerequisites
* **Node.js:** LTS v20+ (`node -v`)
* **PostgreSQL 15+:** Docker Desktop (`docker compose up -d`) or native Windows PostgreSQL
* **Flutter SDK:** 3.x with Android Studio / Android Emulator (API 26+) or USB-debugging Android phone

### Start Backend
```powershell
# 1. Start PostgreSQL container
docker compose up -d

# 2. Configure environment
cd backend
Copy-Item .env.example .env
# Edit .env: set BREVO_API_KEY and OTP_PROVIDER=brevo (or leave OTP_PROVIDER=mock for local testing)

# 3. Install, migrate, seed, and run
npm install
npm run db:migrate
npm run db:seed
npm run dev
```
* **API Root:** `http://localhost:3000/api/v1/health`
* **Swagger UI:** `http://localhost:3000/api/docs`

### Start Flutter Mobile App
```powershell
cd mobile
flutter pub get

# Android Emulator (10.0.2.2 maps to Windows localhost:3000)
flutter run

# Physical Android Phone on same Wi-Fi (replace with your PC's IPv4 from `ipconfig`)
flutter run --dart-define=API_BASE_URL=http://192.168.1.50:3000/api/v1
```

---

## 2. Production Deployment (Ubuntu 22.04 LTS + Nginx + TLS 1.3)

1. **Database:** Provision PostgreSQL 15+ with automated daily `pg_dump` backups (30-day retention; RPO 24h, RTO 4h).
2. **Backend Build & Process Manager:**
   ```bash
   cd backend
   npm ci --omit=dev
   npm run build
   npm run db:migrate
   pm2 start dist/server.js --name mediconnect-api
   ```
3. **Nginx Reverse Proxy (TLS 1.3):**
   ```nginx
   server {
       listen 443 ssl http2;
       server_name api.mediconnect.et;

       ssl_protocols TLSv1.2 TLSv1.3;
       ssl_certificate /etc/letsencrypt/live/api.mediconnect.et/fullchain.pem;
       ssl_certificate_key /etc/letsencrypt/live/api.mediconnect.et/privkey.pem;

       location / {
           proxy_pass http://127.0.0.1:3000;
           proxy_set_header Host $host;
           proxy_set_header X-Real-IP $remote_addr;
           proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
           proxy_set_header X-Forwarded-Proto $scheme;
       }
   }
   ```
