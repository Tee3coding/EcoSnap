//starts the HTTP server
import app from './app.js';
import { env } from './config/env.js';

app.listen(env.port, () => {
  console.log(`API running on http://localhost:${env.port}`);
});