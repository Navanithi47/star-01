import dotenv from 'dotenv';

dotenv.config();

export function loadConfig(overrides = {}) {
  const nodeEnv = overrides.nodeEnv ?? process.env.NODE_ENV ?? 'development';
  const rawPort = overrides.port ?? process.env.PORT ?? '3000';
  const port = Number.parseInt(String(rawPort), 10);

  if (Number.isNaN(port) || port < 1 || port > 65535) {
    throw new Error(`Invalid PORT value: ${rawPort}`);
  }

  return Object.freeze({
    nodeEnv,
    isProduction: nodeEnv === 'production',
    port,
    corsOrigin: overrides.corsOrigin ?? process.env.CORS_ORIGIN ?? '*',
    sqlitePath:
      overrides.sqlitePath ??
      process.env.SQLITE_PATH ??
      './data/clutterx-server.db',
    apiKey: (overrides.apiKey ?? process.env.API_KEY ?? '').trim(),
  });
}
