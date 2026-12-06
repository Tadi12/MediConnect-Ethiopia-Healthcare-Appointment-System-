import { env } from '../config/env';

export type OtpPurpose = 'REGISTER' | 'PASSWORD_RESET';

export interface OtpMessage {
  toEmail: string;
  fullName?: string;
  otpCode: string;
  purpose: OtpPurpose;
  expiresInMinutes: number;
}

export interface OtpProvider {
  sendOtp(message: OtpMessage): Promise<void>;
}

export class BrevoEmailOtpProvider implements OtpProvider {
  constructor(
    private readonly apiKey: string,
    private readonly senderEmail: string,
    private readonly senderName: string
  ) {}

  async sendOtp(message: OtpMessage): Promise<void> {
    if (!this.apiKey) {
      throw new Error('BREVO_API_KEY is not configured');
    }

    const subject =
      message.purpose === 'REGISTER'
        ? 'MediConnect Ethiopia - Verify Your Email'
        : 'MediConnect Ethiopia - Password Reset Code';

    const greeting = message.fullName ? `Hello ${message.fullName},` : 'Hello,';
    const htmlContent = `
      <div style="font-family: Arial, sans-serif; max-width: 480px; margin: 0 auto;">
        <h2 style="color: #0E7490;">MediConnect Ethiopia</h2>
        <p>${greeting}</p>
        <p>Your 6-digit verification code is:</p>
        <div style="font-size: 28px; font-weight: bold; letter-spacing: 6px; padding: 12px 16px; background: #F1F5F9; border-radius: 6px; text-align: center;">
          ${message.otpCode}
        </div>
        <p>This code expires in <strong>${message.expiresInMinutes} minutes</strong>.</p>
        <p style="color: #64748B; font-size: 12px;">If you did not request this, please ignore this email.</p>
      </div>
    `;

    const response = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'accept': 'application/json',
        'content-type': 'application/json',
        'api-key': this.apiKey,
      },
      body: JSON.stringify({
        sender: { name: this.senderName, email: this.senderEmail },
        to: [{ email: message.toEmail, name: message.fullName || message.toEmail }],
        subject,
        htmlContent,
      }),
    });

    if (!response.ok) {
      const text = await response.text();
      throw new Error(`Brevo API error (${response.status}): ${text}`);
    }
  }
}

export class MockOtpProvider implements OtpProvider {
  public readonly sent: OtpMessage[] = [];

  async sendOtp(message: OtpMessage): Promise<void> {
    this.sent.push(message);
    if (env.nodeEnv !== 'test') {
      console.log(
        `[MockOtpProvider] To: ${message.toEmail} | Purpose: ${message.purpose} | OTP: ${message.otpCode}`
      );
    }
  }
}

export function createOtpProvider(): OtpProvider {
  if (env.otpProvider === 'brevo') {
    return new BrevoEmailOtpProvider(
      env.brevoApiKey,
      env.brevoSenderEmail,
      env.brevoSenderName
    );
  }
  return new MockOtpProvider();
}
