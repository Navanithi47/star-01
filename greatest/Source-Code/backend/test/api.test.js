import assert from 'node:assert/strict';
import { after, before, describe, it } from 'node:test';
import { createApp } from '../src/app.js';
import { loadConfig } from '../src/config/env.js';
import { ClutterServerStore } from '../src/db/store.js';

describe('ClutterX Backend API', () => {
  let store;
  let server;
  let baseUrl;

  before(async () => {
    const config = loadConfig({
      nodeEnv: 'production',
      port: 3000,
      sqlitePath: ':memory:',
      apiKey: 'test-secret-key',
    });
    store = new ClutterServerStore(':memory:');
    const app = createApp({ config, store });

    await new Promise((resolve) => {
      server = app.listen(0, '127.0.0.1', resolve);
    });
    const address = server.address();
    baseUrl = `http://127.0.0.1:${address.port}/api/v1`;
  });

  after(async () => {
    await new Promise((resolve) => server.close(resolve));
    store.close();
  });

  it('serves health check without API key', async () => {
    const res = await fetch(`${baseUrl}/health`);
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.status, 'ok');
    assert.equal(body.service, 'clutterx-backend');
  });

  it('rejects protected routes without valid API key', async () => {
    const res = await fetch(`${baseUrl}/presets`);
    assert.equal(res.status, 401);
    const body = await res.json();
    assert.equal(body.error.code, 'UNAUTHORIZED');
  });

  it('returns seeded compression presets', async () => {
    const res = await fetch(`${baseUrl}/presets`, {
      headers: { 'x-api-key': 'test-secret-key' },
    });
    assert.equal(res.status, 200);
    const body = await res.json();
    assert.equal(body.presets.length, 3);
  });

  it('validates and upserts device metadata', async () => {
    const badRes = await fetch(`${baseUrl}/metadata`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({ deviceId: 'ab', items: [] }),
    });
    assert.equal(badRes.status, 400);
    const badBody = await badRes.json();
    assert.equal(badBody.error.code, 'VALIDATION_ERROR');

    const okRes = await fetch(`${baseUrl}/metadata`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({
        deviceId: 'pixel-9-pro',
        items: [
          {
            mediaId: 'm-1',
            displayName: 'IMG_2026.jpg',
            mediaType: 'image',
            sizeBytes: 4200000,
            capturedAt: '2026-12-31T10:00:00.000Z',
          },
        ],
      }),
    });
    assert.equal(okRes.status, 200);
    const okBody = await okRes.json();
    assert.equal(okBody.upserted, 1);

    const listRes = await fetch(`${baseUrl}/metadata?deviceId=pixel-9-pro`, {
      headers: { 'x-api-key': 'test-secret-key' },
    });
    assert.equal(listRes.status, 200);
    const listBody = await listRes.json();
    assert.equal(listBody.items.length, 1);
    assert.equal(listBody.items[0].display_name, 'IMG_2026.jpg');
  });

  it('pushes and pulls optional sync records', async () => {
    const pushRes = await fetch(`${baseUrl}/sync/push`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({
        deviceId: 'pixel-9-pro',
        records: [
          {
            id: 'rec-1',
            title: 'IMG_2026.jpg',
            operationType: 'compression',
            originalBytes: 4200000,
            processedBytes: 1100000,
            isRecoverable: true,
            isRecovered: false,
            createdAt: '2026-12-31T10:05:00.000Z',
          },
        ],
      }),
    });
    assert.equal(pushRes.status, 200);

    const pullRes = await fetch(`${baseUrl}/sync/pull?deviceId=pixel-9-pro`, {
      headers: { 'x-api-key': 'test-secret-key' },
    });
    assert.equal(pullRes.status, 200);
    const pullBody = await pullRes.json();
    assert.equal(pullBody.records.length, 1);
    assert.equal(pullBody.records[0].record_id, 'rec-1');
  });

  it('returns structured 404 and malformed JSON 400 errors', async () => {
    const notFound = await fetch(`${baseUrl}/unknown`, {
      headers: { 'x-api-key': 'test-secret-key' },
    });
    assert.equal(notFound.status, 404);
    const notFoundBody = await notFound.json();
    assert.equal(notFoundBody.error.code, 'NOT_FOUND');

    const badJson = await fetch(`${baseUrl}/metadata`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: '{bad json',
    });
    assert.equal(badJson.status, 400);
    const badJsonBody = await badJson.json();
    assert.equal(badJsonBody.error.code, 'INVALID_JSON');
  });

  it('rejects personal media content fields and preserves monotonic recovery', async () => {
    const rejectContent = await fetch(`${baseUrl}/metadata`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({
        deviceId: 'pixel-9-pro',
        items: [
          {
            mediaId: 'm-2',
            displayName: 'private.jpg',
            mediaType: 'image',
            sizeBytes: 1000,
            capturedAt: '2026-12-31T10:00:00.000Z',
            fileBytes: 'base64-secret-photo',
          },
        ],
      }),
    });
    assert.equal(rejectContent.status, 400);

    await fetch(`${baseUrl}/sync/push`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({
        deviceId: 'pixel-9-pro',
        records: [
          {
            id: 'rec-conflict',
            title: 'Newest',
            operationType: 'compression',
            originalBytes: 2000,
            processedBytes: 800,
            isRecoverable: false,
            isRecovered: true,
            createdAt: '2026-12-31T10:00:00.000Z',
            updatedAt: '2026-12-31T12:00:00.000Z',
          },
        ],
      }),
    });

    await fetch(`${baseUrl}/sync/push`, {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'x-api-key': 'test-secret-key',
      },
      body: JSON.stringify({
        deviceId: 'pixel-9-pro',
        records: [
          {
            id: 'rec-conflict',
            title: 'Stale',
            operationType: 'compression',
            originalBytes: 2000,
            processedBytes: 1200,
            isRecoverable: true,
            isRecovered: false,
            createdAt: '2026-12-31T10:00:00.000Z',
            updatedAt: '2026-12-31T11:00:00.000Z',
          },
        ],
      }),
    });

    const pullRes = await fetch(`${baseUrl}/sync/pull?deviceId=pixel-9-pro`, {
      headers: { 'x-api-key': 'test-secret-key' },
    });
    const pullBody = await pullRes.json();
    const rec = pullBody.records.find((r) => r.record_id === 'rec-conflict');
    assert.equal(rec.title, 'Newest');
    assert.equal(rec.is_recovered, 1);
  });
});
