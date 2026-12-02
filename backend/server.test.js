const test = require('node:test');
const assert = require('node:assert/strict');
const {
  createRelayServer,
  parseAllowedOrigins,
  isOriginAllowed,
  generateRoomId,
  validateCreateRoomPayload,
  validateJoinRoomPayload,
  validateSignalPayload,
  validateRelayMessagePayload,
  validateRegisterReconnectionPayload,
  validateReconnectRoomPayload,
  SlidingWindowRateLimiter,
  PasscodeLockoutTracker,
} = require('./server');

const VALID_KEY_A = 'a'.repeat(64);
const VALID_KEY_B = 'b'.repeat(64);
const VALID_SIG = 'c'.repeat(128);

test('parseAllowedOrigins parses comma-separated origins without wildcard', () => {
  const origins = parseAllowedOrigins('https://a.example, https://b.example ');
  assert.deepEqual(origins, ['https://a.example', 'https://b.example']);
});

test('generateRoomId produces 6-char uppercase room IDs without ambiguous chars', () => {
  const id = generateRoomId({});
  assert.equal(id.length, 6);
  assert.match(id, /^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$/);
});

test('schema validators reject malformed inputs and accept valid ones', () => {
  assert.equal(
    validateCreateRoomPayload({
      roomExpirationMinutes: 15,
      messageExpirationMinutes: 5,
      x25519PublicKey: VALID_KEY_A,
      ed25519PublicKey: VALID_KEY_B,
      signature: VALID_SIG,
    }),
    null
  );
  assert.notEqual(
    validateCreateRoomPayload({
      roomExpirationMinutes: 9999,
      messageExpirationMinutes: 5,
      x25519PublicKey: VALID_KEY_A,
      ed25519PublicKey: VALID_KEY_B,
    }),
    null
  );
  assert.notEqual(
    validateJoinRoomPayload({
      roomId: 'bad',
      x25519PublicKey: 'short',
      ed25519PublicKey: VALID_KEY_B,
    }),
    null
  );
  assert.equal(
    validateSignalPayload({
      roomId: 'ABC234',
      targetSocketId: 'sock-1',
      signalData: { type: 'offer', sdp: 'v=0...' },
    }),
    true
  );
  assert.equal(
    validateSignalPayload({
      roomId: 'ABC234',
      targetSocketId: 'sock-1',
      signalData: { type: 'unknown' },
    }),
    false
  );
  assert.equal(
    validateRelayMessagePayload({
      roomId: 'ABC234',
      encryptedPayload: 'x'.repeat(40),
    }),
    true
  );
  assert.equal(
    validateRelayMessagePayload({
      roomId: 'ABC234',
      encryptedPayload: 'x'.repeat(40000),
    }),
    false
  );
  assert.equal(
    validateRegisterReconnectionPayload({
      roomId: 'ABC234',
      reconnectCode: 'PASS_1234',
      deviceId: '12345678-1234-4123-8123-1234567890ab',
    }),
    null
  );
  assert.notEqual(
    validateReconnectRoomPayload({
      reconnectCode: '!',
      deviceId: 'short',
      x25519PublicKey: VALID_KEY_A,
      ed25519PublicKey: VALID_KEY_B,
      signature: VALID_SIG,
    }),
    null
  );
});

test('SlidingWindowRateLimiter enforces request cap within window', () => {
  const limiter = new SlidingWindowRateLimiter(3, 1000);
  assert.equal(limiter.allow('ip1', 100), true);
  assert.equal(limiter.allow('ip1', 200), true);
  assert.equal(limiter.allow('ip1', 300), true);
  assert.equal(limiter.allow('ip1', 400), false);
  assert.equal(limiter.allow('ip1', 1200), true);
});

test('PasscodeLockoutTracker locks after repeated failures and resets', () => {
  const tracker = new PasscodeLockoutTracker(3, 60000, 60000);
  assert.equal(tracker.isLocked('k', 1000), false);
  assert.equal(tracker.recordFailure('k', 1000), false);
  assert.equal(tracker.recordFailure('k', 2000), false);
  assert.equal(tracker.recordFailure('k', 3000), true);
  assert.equal(tracker.isLocked('k', 4000), true);
  tracker.reset('k');
  assert.equal(tracker.isLocked('k', 4000), false);
});

test('HTTP server serves /health, sets helmet headers, and does not serve frontend', async () => {
  const { server, io, cleanupInterval } = createRelayServer({
    allowedOrigins: ['https://allowed.example'],
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;

  try {
    const healthRes = await fetch(`${baseUrl}/health`, {
      headers: { Origin: 'https://allowed.example' },
    });
    assert.equal(healthRes.status, 200);
    assert.equal(healthRes.headers.get('access-control-allow-origin'), 'https://allowed.example');
    assert.equal(healthRes.headers.get('x-content-type-options'), 'nosniff');
    const healthJson = await healthRes.json();
    assert.equal(healthJson.status, 'ok');

    const disallowedRes = await fetch(`${baseUrl}/health`, {
      headers: { Origin: 'https://evil.example' },
    });
    assert.equal(disallowedRes.headers.get('access-control-allow-origin'), null);

    const rootRes = await fetch(`${baseUrl}/`);
    assert.equal(rootRes.status, 404);

    assert.equal(io.opts.pingInterval, 20000);
    assert.equal(io.opts.pingTimeout, 30000);

    const eioRes = await fetch(`${baseUrl}/socket.io/?EIO=4&transport=polling`);
    assert.equal(eioRes.status, 200);
    const eioBody = await eioRes.text();
    assert.match(eioBody, /^0\{/);
    const eioHandshake = JSON.parse(eioBody.slice(1));
    assert.equal(eioHandshake.pingInterval, 20000);
    assert.equal(eioHandshake.pingTimeout, 30000);

    const blockedSocketRes = await fetch(`${baseUrl}/socket.io/?EIO=4&transport=polling`, {
      headers: { Origin: 'https://evil.example' },
    });
    assert.equal(blockedSocketRes.status, 400);
  } finally {
    clearInterval(cleanupInterval);
    io.close();
    server.close();
  }
});

test('isOriginAllowed handles explicit allowlists, localhost ports, and unset production ALLOWED_ORIGINS', () => {
  assert.equal(
    isOriginAllowed('https://evil.example', ['https://allowed.example'], { explicitAllowlist: true }),
    false
  );
  assert.equal(
    isOriginAllowed('http://localhost:51234', [], { explicitAllowlist: false, isProduction: false }),
    true
  );
  assert.equal(
    isOriginAllowed('http://evil.example', [], { explicitAllowlist: false, isProduction: false }),
    false
  );
  assert.equal(
    isOriginAllowed('https://app.example.com', [], { explicitAllowlist: false, isProduction: true }),
    true
  );
});

test('Engine.IO polling GET and POST succeed with Origin when ALLOWED_ORIGINS is unset in production mode', async () => {
  const { server, io, cleanupInterval } = createRelayServer({ isProduction: true });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;
  const origin = 'https://app.example.com';

  try {
    const getRes = await fetch(`${baseUrl}/socket.io/?EIO=4&transport=polling`, {
      headers: { Origin: origin },
    });
    assert.equal(getRes.status, 200);
    const body = await getRes.text();
    const { sid } = JSON.parse(body.slice(1));

    const postRes = await fetch(`${baseUrl}/socket.io/?EIO=4&transport=polling&sid=${encodeURIComponent(sid)}`, {
      method: 'POST',
      headers: {
        Origin: origin,
        'Content-Type': 'text/plain;charset=UTF-8',
      },
      body: '40',
    });
    assert.equal(postRes.status, 200);
    assert.equal(await postRes.text(), 'ok');
  } finally {
    clearInterval(cleanupInterval);
    io.close();
    server.close();
  }
});
