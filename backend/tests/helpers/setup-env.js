// Fake configuration so the app can be imported in tests. No real database, ImageKit,
// Gemini or Firebase is ever contacted (the database is replaced by a fake in each test).
// dotenv never overrides a variable that is already set, so a developer's real .env is ignored.
Object.assign(process.env, {
  DB_HOST: 'test',
  DB_USER: 'test',
  DB_NAME: 'test',
  JWT_SECRET: 'test-secret',
  JWT_EXPIRES_IN: '1h',
  GEMINI_API_KEY: 'test',
  GEMINI_MODEL: 'test',
  IMAGEKIT_PRIVATE_KEY: 'test',
  IMAGEKIT_PUBLIC_KEY: 'test',
  IMAGEKIT_URL_ENDPOINT: 'https://ik.imagekit.io/test',
  FIREBASE_SERVICE_ACCOUNT_PATH: '',
  SMTP_HOST: '',
  REMINDERS_ENABLED: 'false',
});
