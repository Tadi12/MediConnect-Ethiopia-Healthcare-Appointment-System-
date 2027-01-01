import dotenv from 'dotenv';

dotenv.config();

export const env = {
  port: Number(process.env.PORT || 3000),
  nodeEnv: process.env.NODE_ENV || 'development',
  databaseUrl:
    process.env.DATABASE_URL ||
    'postgresql://mediconnect:mediconnect_dev_password@localhost:5433/mediconnect',
  jwtAccessSecret:
    process.env.JWT_ACCESS_SECRET || 'dev_access_secret_change_in_production_32c',
  jwtRefreshSecret:
    process.env.JWT_REFRESH_SECRET || 'dev_refresh_secret_change_in_production_32c',
  qrHmacSecret:
    process.env.QR_HMAC_SECRET || 'dev_qr_hmac_secret_change_in_production_32c',
  otpProvider: process.env.OTP_PROVIDER || 'mock',
  brevoApiKey: process.env.BREVO_API_KEY || '',
  brevoSenderEmail: process.env.BREVO_SENDER_EMAIL || 'noreply@mediconnect.et',
  brevoSenderName: process.env.BREVO_SENDER_NAME || 'MediConnect Ethiopia',
  schedulerEnabled: process.env.SCHEDULER_ENABLED !== 'false',
  schedulerIntervalMs: Number(process.env.SCHEDULER_INTERVAL_MS || 60_000),
  missedGraceMinutes: Number(process.env.MISSED_GRACE_MINUTES || 30),
  firebaseServiceAccountJson:
    process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '',
  sentryDsn: process.env.SENTRY_DSN || '',
  sentryEnvironment: process.env.SENTRY_ENVIRONMENT || '',
  sentryTracesSampleRate: Number(
    process.env.SENTRY_TRACES_SAMPLE_RATE || 0
  ),
  telebirrBaseUrl: process.env.TELEBIRR_BASE_URL || '',
  telebirrAppId: process.env.TELEBIRR_APP_ID || '',
  telebirrSecret: process.env.TELEBIRR_SECRET || '',
  cbeBirrBaseUrl: process.env.CBE_BIRR_BASE_URL || '',
  cbeBirrAppId: process.env.CBE_BIRR_APP_ID || '',
  cbeBirrSecret: process.env.CBE_BIRR_SECRET || '',
  chapaSecretKey: process.env.CHAPA_SECRET_KEY || '',
  chapaWebhookSecret: process.env.CHAPA_WEBHOOK_SECRET || '',
  chapaBaseUrl: process.env.CHAPA_BASE_URL || 'https://api.chapa.global/v2',
  chapaMode: (process.env.CHAPA_MODE || 'test').toLowerCase(),
  chapaCallbackUrl: process.env.CHAPA_CALLBACK_URL || '',
  chapaReturnUrl: process.env.CHAPA_RETURN_URL || 'mediconnect://payment-result',
  chapaWebhookUrl: process.env.CHAPA_WEBHOOK_URL || '',
  agoraAppId: process.env.AGORA_APP_ID || '',
  agoraAppCertificate: process.env.AGORA_APP_CERTIFICATE || '',
};
