import { Router } from 'express';
import { validateBody, validateQuery } from '../middleware/validate.js';
import {
  pullSyncQuerySchema,
  pushSyncBodySchema,
} from '../validators/schemas.js';

export function createSyncRouter(store) {
  const router = Router();

  router.post('/sync/push', validateBody(pushSyncBodySchema), (req, res) => {
    const { deviceId, records } = req.validatedBody;
    const result = store.pushSyncRecords(deviceId, records);
    res.status(200).json({ deviceId, ...result });
  });

  router.get('/sync/pull', validateQuery(pullSyncQuerySchema), (req, res) => {
    const { deviceId, since } = req.validatedQuery;
    const records = store.pullSyncRecords(deviceId, since ?? null);
    res.json({ deviceId, records });
  });

  return router;
}
