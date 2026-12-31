import { Router } from 'express';

export function createPresetsRouter(store) {
  const router = Router();

  router.get('/presets', (_req, res) => {
    const presets = store.getPresets();
    res.json({ presets });
  });

  return router;
}
