import dotenv from 'dotenv';

dotenv.config();

export const env = {
  port: Number(process.env.PORT || 3000),
  nodeEnv: process.env.NODE_ENV || 'development',
  databaseUrl:
    process.env.DATABASE_URL ||
    'postgresql://mediconnect:mediconnect_dev_password@localhost:5432/mediconnect',
  otpProvider: process.env.OTP_PROVIDER || 'mock',
};
