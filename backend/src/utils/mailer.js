import nodemailer from 'nodemailer';
import { env } from '../config/env.js';

const useScript = Boolean(env.mailScript.url);

let transporter = null;
if (!useScript && env.smtp.host) {
  transporter = nodemailer.createTransport({
    host: env.smtp.host,
    port: env.smtp.port,
    secure: env.smtp.port === 465,
    auth: env.smtp.user ? { user: env.smtp.user, pass: env.smtp.pass } : undefined,
    connectionTimeout: 8000,
    greetingTimeout: 8000,
    socketTimeout: 10000,
  });
}

export function senderName(from) {
  const match = /^\s*"?([^"<]*?)"?\s*<[^>]+>\s*$/.exec(from);
  return match && match[1].trim() ? match[1].trim() : 'EcoSnap';
}

async function sendWithScript({ to, subject, text }) {
  const res = await fetch(env.mailScript.url, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ secret: env.mailScript.secret, to, subject, text, name: senderName(env.smtp.from) }),
    signal: AbortSignal.timeout(12000),
  });
  const body = await res.text();
  let result = null;
  try {
    result = JSON.parse(body);
  } catch {
    throw new Error(`Mail script returned ${res.status}: ${body.slice(0, 120)}`);
  }
  if (!result.ok) throw new Error(`Mail script refused: ${result.error ?? 'unknown error'}`);
}

export async function sendMail({ to, subject, text }) {
  if (!useScript && !transporter) {
    console.log(`\n[mail not configured] To: ${to}\nSubject: ${subject}\n${text}\n`);
    return;
  }
  try {
    if (useScript) await sendWithScript({ to, subject, text });
    else await transporter.sendMail({ from: env.smtp.from, to, subject, text });
  } catch (err) {
    console.error('Could not send email:', err.message);
  }
}
