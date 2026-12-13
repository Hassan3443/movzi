import { buildApp } from './app.js';
import { config } from './config.js';

const app = await buildApp({ logger: false });

try {
  await app.listen({ port: config.port, host: config.host });
  const mode = config.dev ? 'dev (OTP codes returned in the response)' : 'production';
  // eslint-disable-next-line no-console
  console.log(
    `MOVZI backend on http://localhost:${config.port} — ${mode}\n` +
      `  demo app:  http://localhost:${config.port}/\n` +
      `  API:       http://localhost:${config.port}/api/v1\n` +
      `  database:  ${config.dbPath}`,
  );
} catch (err) {
  // eslint-disable-next-line no-console
  console.error(err);
  process.exit(1);
}

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.on(signal, async () => {
    await app.close();
    process.exit(0);
  });
}
