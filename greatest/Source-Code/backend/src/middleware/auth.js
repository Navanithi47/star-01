import crypto from 'node:crypto';

export function createApiKeyAuth(apiKey) {
  return function apiKeyAuth(req, res, next) {
    if (!apiKey) {
      return next();
    }

    const provided = String(req.get('x-api-key') ?? '');
    const expectedBuf = Buffer.from(apiKey, 'utf8');
    const providedBuf = Buffer.from(provided, 'utf8');

    const matches =
      expectedBuf.length === providedBuf.length &&
      crypto.timingSafeEqual(expectedBuf, providedBuf);

    if (!matches) {
      return res.status(401).json({
        error: {
          code: 'UNAUTHORIZED',
          message: 'Missing or invalid API key.',
        },
      });
    }

    return next();
  };
}
