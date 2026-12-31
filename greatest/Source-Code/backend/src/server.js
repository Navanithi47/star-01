import { createApp } from './app.js';
import { loadConfig } from './config/env.js';
import { ClutterServerStore } from './db/store.js';

const config = loadConfig();
const store = new ClutterServerStore(config.sqlitePath);
const app = createApp({ config, store });

const server = app.listen(config.port, () => {
  console.log(
    `ClutterX backend listening on port ${config.port} (${config.nodeEnv})`
  );
});

function shutdown() {
  server.close(() => {
    store.close();
    process.exit(0);
  });
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
