import nodemailer from 'nodemailer';
import { env } from '../config/env.js';

let transporter = null;
if (env.smtp.host) {
  transporter = nodemailer.createTransport({
    host: env.smtp.host,
    port: env.smtp.port,
    secure: env.smtp.port === 465,
    auth: env.smtp.user ? { user: env.smtp.user, pass: env.smtp.pass } : undefined,
  });
}

// Sends an email. When no mail server is configured (SMTP_HOST is empty) the message is printed
// in the server console instead, which is enough for development and demos.
// It never throws, so a mail problem cannot reveal whether an account exists.
export async function sendMail({ to, subject, text }) {
  if (!transporter) {
    console.log(`\n[mail not configured] To: ${to}\nSubject: ${subject}\n${text}\n`);
    return;
  }
  try {
    await transporter.sendMail({ from: env.smtp.from, to, subject, text });
  } catch (err) {
    console.error('Could not send email:', err.message);
  }
}
