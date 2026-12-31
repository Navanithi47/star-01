import { Router } from 'express';
import { validateBody, validateQuery } from '../middleware/validate.js';
import {
  listMetadataQuerySchema,
  upsertMetadataBodySchema,
} from '../validators/schemas.js';

export function createMetadataRouter(store) {
  const router = Router();

  router.get('/metadata', validateQuery(listMetadataQuerySchema), (req, res) => {
    const { deviceId, limit } = req.validatedQuery;
    const items = store.listMetadata(deviceId, limit);
    res.json({ deviceId, items });
  });

  router.post('/metadata', validateBody(upsertMetadataBodySchema), (req, res) => {
    const { deviceId, items } = req.validatedBody;
    const result = store.upsertMetadata(deviceId, items);
    res.status(200).json({ deviceId, ...result });
  });

  return router;
}
