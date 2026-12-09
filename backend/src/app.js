import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { env } from './config/env.js';
import routes from './routes/index.js';
import { errorHandler } from './middleware/errorHandler.js';

const app = express();

if (env.trustProxy) app.set('trust proxy', 1);

app.use(helmet());
app.use(cors({ origin: env.corsOrigins }));
app.use(express.json());

app.use('/api', routes);

app.use((req, res) => res.status(404).json({ error: 'Not found' }));
app.use(errorHandler);

export default app;