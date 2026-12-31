import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import { createApiKeyAuth } from './middleware/auth.js';
import {
  createErrorHandler,
  notFoundHandler,
} from './middleware/errorHandler.js';
import { createHealthRouter } from './routes/health.routes.js';
import { createMetadataRouter } from './routes/metadata.routes.js';
import { createPresetsRouter } from './routes/presets.routes.js';
import { createSyncRouter } from './routes/sync.routes.js';

export function createApp({ config, store }) {
  const app = express();

  app.disable('x-powered-by');
  app.use(helmet());
  app.use(cors({ origin: config.corsOrigin }));
  app.use(express.json({ limit: '1mb' }));

  app.use('/api/v1', createHealthRouter());

  const apiAuth = createApiKeyAuth(config.apiKey);
  app.use('/api/v1', apiAuth, createPresetsRouter(store));
  app.use('/api/v1', apiAuth, createMetadataRouter(store));
  app.use('/api/v1', apiAuth, createSyncRouter(store));

  app.use(notFoundHandler);
  app.use(createErrorHandler(config.isProduction));

  return app;
}
