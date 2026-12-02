const crypto = require('crypto');
const express = require('express');
const http = require('http');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { Server } = require('socket.io');

const PORT = Number(process.env.PORT) || 3000;
const IS_PRODUCTION = process.env.NODE_ENV === 'production';

const LOCAL_ORIGIN_REGEX = /^https?:\/\/(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$/i;
const HTTPS_ORIGIN_REGEX = /^https:\/\/[a-z0-9.-]+(:\d+)?$/i;

function parseAllowedOrigins(raw) {
  if (raw && raw.trim().length > 0) {
    return raw
      .split(',')
      .map((origin) => origin.trim())
      .filter(Boolean);
  }
  if (IS_PRODUCTION) {
    return [];
  }
  return [
    'http://localhost:3000',
    'http://localhost:8080',
    'http://127.0.0.1:3000',
    'http://127.0.0.1:8080',
  ];
}

function isOriginAllowed(origin, origins, { explicitAllowlist = false, isProduction = IS_PRODUCTION } = {}) {
  if (!origin) return true;
  if (origins.includes(origin)) return true;
  if (explicitAllowlist) return false;
  if (LOCAL_ORIGIN_REGEX.test(origin)) return true;
  if (isProduction && HTTPS_ORIGIN_REGEX.test(origin)) return true;
  return false;
}

const allowedOrigins = parseAllowedOrigins(process.env.ALLOWED_ORIGINS);

// Validation constants and schemas
const ROOM_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const HEX_KEY_REGEX = /^[0-9a-fA-F]{64}$/;
const HEX_SIG_REGEX = /^[0-9a-fA-F]{128}$/;
const ROOM_ID_REGEX = /^[A-Za-z0-9_-]{4,32}$/;
const CUSTOM_ROOM_ID_REGEX = /^[A-Za-z0-9]{10}$/;
const RECONNECT_CODE_REGEX = /^[A-Za-z0-9_-]{4,32}$/;
const DEVICE_ID_REGEX = /^[A-Za-z0-9_-]{8,64}$/;
const MAX_SIGNAL_BYTES = 32 * 1024;
const MAX_PAYLOAD_CHARS = 32 * 1024;
const MAX_HTTP_BUFFER_BYTES = 64 * 1024;

function isPlainObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

function validateCreateRoomPayload(config) {
  if (!isPlainObject(config)) return 'Invalid room configuration payload.';
  const {
    roomExpirationMinutes,
    messageExpirationMinutes,
    x25519PublicKey,
    ed25519PublicKey,
    signature,
    customRoomId,
  } = config;

  if (
    typeof roomExpirationMinutes !== 'number' ||
    !Number.isInteger(roomExpirationMinutes) ||
    roomExpirationMinutes < 1 ||
    roomExpirationMinutes > 1440
  ) {
    return 'roomExpirationMinutes must be an integer between 1 and 1440.';
  }
  if (
    typeof messageExpirationMinutes !== 'number' ||
    !Number.isInteger(messageExpirationMinutes) ||
    messageExpirationMinutes < 0 ||
    messageExpirationMinutes > 1440
  ) {
    return 'messageExpirationMinutes must be an integer between 0 and 1440.';
  }
  if (typeof x25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(x25519PublicKey)) {
    return 'Invalid X25519 public key format.';
  }
  if (typeof ed25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(ed25519PublicKey)) {
    return 'Invalid Ed25519 public key format.';
  }
  if (signature !== undefined && (typeof signature !== 'string' || !HEX_SIG_REGEX.test(signature))) {
    return 'Invalid signature format.';
  }
  if (customRoomId !== undefined) {
    if (typeof customRoomId !== 'string' || !CUSTOM_ROOM_ID_REGEX.test(customRoomId.trim())) {
      return 'Custom Room ID must be exactly 10 alphanumeric characters.';
    }
  }
  return null;
}

function validateJoinRoomPayload(data) {
  if (!isPlainObject(data)) return 'Invalid join payload.';
  const { roomId, x25519PublicKey, ed25519PublicKey, signature } = data;
  if (typeof roomId !== 'string' || !ROOM_ID_REGEX.test(roomId.trim())) {
    return 'Invalid room ID format.';
  }
  if (typeof x25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(x25519PublicKey)) {
    return 'Invalid X25519 public key format.';
  }
  if (typeof ed25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(ed25519PublicKey)) {
    return 'Invalid Ed25519 public key format.';
  }
  if (signature !== undefined && (typeof signature !== 'string' || !HEX_SIG_REGEX.test(signature))) {
    return 'Invalid signature format.';
  }
  return null;
}

function validateSignalPayload(data) {
  if (!isPlainObject(data)) return false;
  const { roomId, targetSocketId, signalData } = data;
  if (typeof roomId !== 'string' || !ROOM_ID_REGEX.test(roomId.trim())) return false;
  if (typeof targetSocketId !== 'string' || targetSocketId.length === 0 || targetSocketId.length > 64) {
    return false;
  }
  if (!isPlainObject(signalData)) return false;
  if (!['offer', 'answer', 'candidate'].includes(signalData.type)) return false;
  try {
    if (Buffer.byteLength(JSON.stringify(signalData), 'utf8') > MAX_SIGNAL_BYTES) {
      return false;
    }
  } catch {
    return false;
  }
  return true;
}

function validateRelayMessagePayload(data) {
  if (!isPlainObject(data)) return false;
  const { roomId, encryptedPayload } = data;
  if (typeof roomId !== 'string' || !ROOM_ID_REGEX.test(roomId.trim())) return false;
  if (
    typeof encryptedPayload !== 'string' ||
    encryptedPayload.length < 28 ||
    encryptedPayload.length > MAX_PAYLOAD_CHARS
  ) {
    return false;
  }
  return true;
}

function validateRegisterReconnectionPayload(data) {
  if (!isPlainObject(data)) return 'Invalid registration payload.';
  const { roomId, reconnectCode, deviceId } = data;
  if (typeof roomId !== 'string' || !ROOM_ID_REGEX.test(roomId.trim())) {
    return 'Invalid room ID format.';
  }
  if (typeof reconnectCode !== 'string' || !RECONNECT_CODE_REGEX.test(reconnectCode.trim())) {
    return 'Passcode must be 4-32 alphanumeric, hyphen, or underscore characters.';
  }
  if (typeof deviceId !== 'string' || !DEVICE_ID_REGEX.test(deviceId.trim())) {
    return 'Invalid device identifier.';
  }
  return null;
}

function validateReconnectRoomPayload(data) {
  if (!isPlainObject(data)) return 'Invalid reconnection payload.';
  const { reconnectCode, deviceId, x25519PublicKey, ed25519PublicKey, signature } = data;
  if (typeof reconnectCode !== 'string' || !RECONNECT_CODE_REGEX.test(reconnectCode.trim())) {
    return 'Invalid reconnection passcode format.';
  }
  if (typeof deviceId !== 'string' || !DEVICE_ID_REGEX.test(deviceId.trim())) {
    return 'Invalid device identifier.';
  }
  if (typeof x25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(x25519PublicKey)) {
    return 'Invalid X25519 public key format.';
  }
  if (typeof ed25519PublicKey !== 'string' || !HEX_KEY_REGEX.test(ed25519PublicKey)) {
    return 'Invalid Ed25519 public key format.';
  }
  if (typeof signature !== 'string' || !HEX_SIG_REGEX.test(signature)) {
    return 'Invalid signature format.';
  }
  return null;
}

class SlidingWindowRateLimiter {
  constructor(maxRequests, windowMs) {
    this.maxRequests = maxRequests;
    this.windowMs = windowMs;
    this.buckets = new Map();
  }

  allow(key, now = Date.now()) {
    const cutoff = now - this.windowMs;
    const timestamps = this.buckets.get(key) || [];
    const active = timestamps.filter((t) => t > cutoff);
    if (active.length >= this.maxRequests) {
      this.buckets.set(key, active);
      return false;
    }
    active.push(now);
    this.buckets.set(key, active);
    return true;
  }

  prune(now = Date.now()) {
    const cutoff = now - this.windowMs;
    for (const [key, timestamps] of this.buckets.entries()) {
      const active = timestamps.filter((t) => t > cutoff);
      if (active.length === 0) {
        this.buckets.delete(key);
      } else {
        this.buckets.set(key, active);
      }
    }
  }
}

class PasscodeLockoutTracker {
  constructor(maxFailures = 5, windowMs = 15 * 60 * 1000, lockoutMs = 15 * 60 * 1000) {
    this.maxFailures = maxFailures;
    this.windowMs = windowMs;
    this.lockoutMs = lockoutMs;
    this.records = new Map();
  }

  isLocked(key, now = Date.now()) {
    const entry = this.records.get(key);
    if (!entry) return false;
    if (entry.lockedUntil && entry.lockedUntil > now) {
      return true;
    }
    if (entry.lockedUntil && entry.lockedUntil <= now) {
      this.records.delete(key);
    }
    return false;
  }

  recordFailure(key, now = Date.now()) {
    const cutoff = now - this.windowMs;
    const entry = this.records.get(key) || { failures: [], lockedUntil: 0 };
    entry.failures = entry.failures.filter((t) => t > cutoff);
    entry.failures.push(now);
    if (entry.failures.length >= this.maxFailures) {
      entry.lockedUntil = now + this.lockoutMs;
    }
    this.records.set(key, entry);
    return entry.lockedUntil > now;
  }

  reset(key) {
    this.records.delete(key);
  }
}

function getClientIp(socket) {
  const forwarded = socket.handshake.headers['x-forwarded-for'];
  if (typeof forwarded === 'string' && forwarded.length > 0) {
    return forwarded.split(',')[0].trim();
  }
  return socket.handshake.address || 'unknown';
}

function generateRoomId(existingRooms) {
  let id;
  do {
    id = '';
    for (let i = 0; i < 6; i++) {
      id += ROOM_CHARS.charAt(crypto.randomInt(0, ROOM_CHARS.length));
    }
  } while (existingRooms[id]);
  return id;
}

function createRelayServer(options = {}) {
  const hasExplicitAllowlist =
    options.allowedOrigins !== undefined ||
    Boolean(process.env.ALLOWED_ORIGINS && process.env.ALLOWED_ORIGINS.trim().length > 0);
  const origins =
    options.allowedOrigins ?? parseAllowedOrigins(process.env.ALLOWED_ORIGINS);
  const isProdMode = options.isProduction ?? IS_PRODUCTION;
  const checkOrigin = (origin) =>
    isOriginAllowed(origin, origins, {
      explicitAllowlist: hasExplicitAllowlist,
      isProduction: isProdMode,
    });
  const app = express();
  app.set('trust proxy', 1);
  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: {
          defaultSrc: ["'none'"],
        },
      },
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    })
  );

  app.use((req, res, next) => {
    const origin = req.headers.origin;
    if (origin) {
      if (checkOrigin(origin)) {
        res.setHeader('Access-Control-Allow-Origin', origin);
        res.setHeader('Vary', 'Origin');
        res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
      } else if (req.method === 'OPTIONS') {
        return res.sendStatus(403);
      }
    }
    if (req.method === 'OPTIONS') {
      return res.sendStatus(204);
    }
    next();
  });

  app.use(
    rateLimit({
      windowMs: 60 * 1000,
      max: 60,
      standardHeaders: true,
      legacyHeaders: false,
    })
  );

  const server = http.createServer(app);
  const io = new Server(server, {
    pingInterval: Number(process.env.PING_INTERVAL_MS) || 20000,
    pingTimeout: Number(process.env.PING_TIMEOUT_MS) || 30000,
    maxHttpBufferSize: MAX_HTTP_BUFFER_BYTES,
    cors: {
      origin: (origin, callback) => {
        if (checkOrigin(origin)) {
          return callback(null, true);
        }
        return callback(new Error('Origin not allowed'), false);
      },
      methods: ['GET', 'POST'],
    },
  });

  const rooms = {};
  const reconnectableRooms = {};
  const pendingReconnections = {};

  const ipRoomOpLimiter = new SlidingWindowRateLimiter(20, 60 * 1000);
  const socketRoomOpLimiter = new SlidingWindowRateLimiter(10, 60 * 1000);
  const socketMessageLimiter = new SlidingWindowRateLimiter(120, 10 * 1000);
  const lockoutTracker = new PasscodeLockoutTracker();

  const cleanupInterval = setInterval(() => {
    ipRoomOpLimiter.prune();
    socketRoomOpLimiter.prune();
    socketMessageLimiter.prune();
  }, 5 * 60 * 1000);
  cleanupInterval.unref();

  function destroyRoom(roomId) {
    const room = rooms[roomId];
    if (!room) return;

    if (room.destroyTimeoutId) {
      clearTimeout(room.destroyTimeoutId);
    }

    for (const [code, pending] of Object.entries(pendingReconnections)) {
      if (pending.roomId === roomId) {
        delete pendingReconnections[code];
      }
    }

    io.to(roomId).emit('room-destroyed', { roomId });

    const sockets = io.sockets.adapter.rooms.get(roomId);
    if (sockets) {
      for (const socketId of sockets) {
        const s = io.sockets.sockets.get(socketId);
        if (s) {
          s.leave(roomId);
        }
      }
    }

    delete rooms[roomId];
  }

  function safeAck(callback, payload) {
    if (typeof callback === 'function') {
      callback(payload);
    }
  }

  io.on('connection', (socket) => {
    const clientIp = getClientIp(socket);

    function checkRoomOpRateLimit(callback) {
      if (!ipRoomOpLimiter.allow(clientIp) || !socketRoomOpLimiter.allow(socket.id)) {
        safeAck(callback, {
          success: false,
          error: 'Rate limit exceeded. Please wait before trying again.',
        });
        return false;
      }
      return true;
    }

    // 1. Create Room
    socket.on('create-room', (config, callback) => {
      try {
        if (!checkRoomOpRateLimit(callback)) return;
        const validationError = validateCreateRoomPayload(config);
        if (validationError) {
          return safeAck(callback, { success: false, error: validationError });
        }

        const {
          roomExpirationMinutes,
          messageExpirationMinutes,
          x25519PublicKey,
          ed25519PublicKey,
          signature,
          customRoomId,
        } = config;

        let roomId;
        if (customRoomId) {
          roomId = customRoomId.trim().toUpperCase();
          if (rooms[roomId]) {
            return safeAck(callback, {
              success: false,
              error: 'This code is already active. Please choose another one.',
            });
          }
        } else {
          roomId = generateRoomId(rooms);
        }

        const expirationTime = Date.now() + roomExpirationMinutes * 60 * 1000;
        const destroyTimeoutId = setTimeout(() => {
          destroyRoom(roomId);
        }, roomExpirationMinutes * 60 * 1000);

        rooms[roomId] = {
          id: roomId,
          expirationTime,
          messageExpirationMinutes,
          peers: [
            {
              socketId: socket.id,
              x25519PublicKey,
              ed25519PublicKey,
              signature,
            },
          ],
          destroyTimeoutId,
        };

        socket.join(roomId);

        safeAck(callback, {
          success: true,
          roomId,
          expirationTime,
          messageExpirationMinutes,
        });
      } catch {
        safeAck(callback, { success: false, error: 'Internal relay error during room creation' });
      }
    });

    // 2. Join Room
    socket.on('join-room', (data, callback) => {
      try {
        if (!checkRoomOpRateLimit(callback)) return;
        const validationError = validateJoinRoomPayload(data);
        if (validationError) {
          return safeAck(callback, { success: false, error: validationError });
        }

        const roomId = data.roomId.trim().toUpperCase();
        const { x25519PublicKey, ed25519PublicKey, signature } = data;
        const room = rooms[roomId];

        if (!room) {
          return safeAck(callback, { success: false, error: 'Room not found or has expired' });
        }

        const existingPeerIndex = room.peers.findIndex(
          (p) => p.ed25519PublicKey === ed25519PublicKey
        );
        if (existingPeerIndex !== -1) {
          const oldSocketId = room.peers[existingPeerIndex].socketId;
          room.peers[existingPeerIndex].socketId = socket.id;
          socket.join(roomId);

          const otherPeer = room.peers.find((_, idx) => idx !== existingPeerIndex);
          if (otherPeer) {
            io.to(otherPeer.socketId).emit('peer-reconnected', {
              oldSocketId,
              newSocketId: socket.id,
              ed25519PublicKey,
            });
          }

          return safeAck(callback, {
            success: true,
            roomId,
            expirationTime: room.expirationTime,
            messageExpirationMinutes: room.messageExpirationMinutes,
            peer: otherPeer
              ? {
                  socketId: otherPeer.socketId,
                  x25519PublicKey: otherPeer.x25519PublicKey,
                  ed25519PublicKey: otherPeer.ed25519PublicKey,
                  signature: otherPeer.signature,
                }
              : null,
          });
        }

        if (room.peers.length >= 2) {
          return safeAck(callback, { success: false, error: 'Room is full (max 2 peers)' });
        }

        room.peers.push({
          socketId: socket.id,
          x25519PublicKey,
          ed25519PublicKey,
          signature,
        });

        socket.join(roomId);

        const otherPeer = room.peers.find((p) => p.socketId !== socket.id);
        if (otherPeer) {
          io.to(otherPeer.socketId).emit('peer-joined', {
            socketId: socket.id,
            x25519PublicKey,
            ed25519PublicKey,
            signature,
          });
        }

        safeAck(callback, {
          success: true,
          roomId,
          expirationTime: room.expirationTime,
          messageExpirationMinutes: room.messageExpirationMinutes,
          peer: otherPeer
            ? {
                socketId: otherPeer.socketId,
                x25519PublicKey: otherPeer.x25519PublicKey,
                ed25519PublicKey: otherPeer.ed25519PublicKey,
                signature: otherPeer.signature,
              }
            : null,
        });
      } catch {
        safeAck(callback, { success: false, error: 'Internal relay error during join' });
      }
    });

    // 3. WebRTC Signal Relay
    socket.on('signal', (data) => {
      if (!socketMessageLimiter.allow(socket.id)) return;
      if (!validateSignalPayload(data)) return;

      const roomId = data.roomId.trim().toUpperCase();
      const room = rooms[roomId];
      if (!room) return;

      const senderInRoom = room.peers.some((p) => p.socketId === socket.id);
      if (!senderInRoom) return;

      const targetPeer = room.peers.find(
        (p) => p.socketId === data.targetSocketId && p.socketId !== socket.id
      );
      if (targetPeer) {
        io.to(data.targetSocketId).emit('signal', {
          senderSocketId: socket.id,
          signalData: data.signalData,
        });
      }
    });

    // 4. Relay Encrypted Message (Fallback if WebRTC data channel fails/NAT block)
    socket.on('relay-message', (data) => {
      if (!socketMessageLimiter.allow(socket.id)) return;
      if (!validateRelayMessagePayload(data)) return;

      const roomId = data.roomId.trim().toUpperCase();
      const room = rooms[roomId];
      if (!room) return;

      const senderInRoom = room.peers.some((p) => p.socketId === socket.id);
      if (!senderInRoom) return;

      const otherPeer = room.peers.find((p) => p.socketId !== socket.id);
      if (otherPeer) {
        io.to(otherPeer.socketId).emit('relayed-message', {
          senderSocketId: socket.id,
          encryptedPayload: data.encryptedPayload,
        });
      }
    });

    // 5. Explicit Destroy Room
    socket.on('destroy-room', (data) => {
      if (!isPlainObject(data) || typeof data.roomId !== 'string' || !ROOM_ID_REGEX.test(data.roomId.trim())) {
        return;
      }
      const roomId = data.roomId.trim().toUpperCase();
      const room = rooms[roomId];
      if (!room) return;

      const isPeer = room.peers.some((p) => p.socketId === socket.id);
      if (isPeer) {
        destroyRoom(roomId);
      }
    });

    // 7. Register Reconnection Passcode
    socket.on('register-reconnection', (data, callback) => {
      try {
        if (!checkRoomOpRateLimit(callback)) return;
        const validationError = validateRegisterReconnectionPayload(data);
        if (validationError) {
          return safeAck(callback, { success: false, error: validationError });
        }

        const roomId = data.roomId.trim().toUpperCase();
        const reconnectCode = data.reconnectCode.trim().toUpperCase();
        const deviceId = data.deviceId.trim();

        const room = rooms[roomId];
        if (!room) {
          return safeAck(callback, { success: false, error: 'Active room not found.' });
        }

        const peer = room.peers.find((p) => p.socketId === socket.id);
        if (!peer) {
          return safeAck(callback, {
            success: false,
            error: 'Unauthorized: You are not a peer in this room.',
          });
        }

        if (!pendingReconnections[reconnectCode]) {
          pendingReconnections[reconnectCode] = {
            roomId,
            peers: [],
          };
        }

        const pending = pendingReconnections[reconnectCode];
        if (pending.roomId !== roomId) {
          return safeAck(callback, {
            success: false,
            error: 'This code is already claimed by another session.',
          });
        }

        if (!pending.peers.some((p) => p.deviceId === deviceId)) {
          pending.peers.push({
            deviceId,
            socketId: socket.id,
            ed25519PublicKey: peer.ed25519PublicKey,
            x25519PublicKey: peer.x25519PublicKey,
          });
        }

        if (pending.peers.length >= 2) {
          reconnectableRooms[reconnectCode] = {
            code: reconnectCode,
            peers: pending.peers.map((p) => ({
              deviceId: p.deviceId,
              ed25519PublicKey: p.ed25519PublicKey,
              x25519PublicKey: p.x25519PublicKey,
            })),
          };

          io.to(roomId).emit('reconnection-registered', { reconnectCode });
          delete pendingReconnections[reconnectCode];
        }

        safeAck(callback, { success: true });
      } catch {
        safeAck(callback, { success: false, error: 'Internal relay error.' });
      }
    });

    // 8. Reconnect via Passcode
    socket.on('reconnect-room', (data, callback) => {
      try {
        if (!checkRoomOpRateLimit(callback)) return;
        const validationError = validateReconnectRoomPayload(data);
        if (validationError) {
          return safeAck(callback, { success: false, error: validationError });
        }

        const reconnectCode = data.reconnectCode.trim().toUpperCase();
        const deviceId = data.deviceId.trim();
        const { x25519PublicKey, ed25519PublicKey, signature } = data;

        const ipLockKey = `ip:${clientIp}`;
        const codeLockKey = `ip:${clientIp}:code:${reconnectCode}`;
        if (lockoutTracker.isLocked(ipLockKey) || lockoutTracker.isLocked(codeLockKey)) {
          return safeAck(callback, {
            success: false,
            error: 'Too many failed reconnection attempts. Please wait before trying again.',
          });
        }

        const savedRoom = reconnectableRooms[reconnectCode];
        if (!savedRoom) {
          lockoutTracker.recordFailure(ipLockKey);
          lockoutTracker.recordFailure(codeLockKey);
          return safeAck(callback, {
            success: false,
            error: 'Reconnection passcode not found or expired.',
          });
        }

        const registeredPeer = savedRoom.peers.find((p) => p.deviceId === deviceId);
        if (!registeredPeer) {
          lockoutTracker.recordFailure(ipLockKey);
          lockoutTracker.recordFailure(codeLockKey);
          return safeAck(callback, {
            success: false,
            error: 'Unauthorized: This device is not registered to use this passcode.',
          });
        }

        if (registeredPeer.ed25519PublicKey !== ed25519PublicKey) {
          lockoutTracker.recordFailure(ipLockKey);
          lockoutTracker.recordFailure(codeLockKey);
          return safeAck(callback, {
            success: false,
            error: 'Security alert: Identity key mismatch for this device.',
          });
        }

        lockoutTracker.reset(ipLockKey);
        lockoutTracker.reset(codeLockKey);

        let room = rooms[reconnectCode];
        if (!room) {
          const roomExpirationMinutes = 30;
          const expirationTime = Date.now() + roomExpirationMinutes * 60 * 1000;
          const destroyTimeoutId = setTimeout(() => {
            destroyRoom(reconnectCode);
          }, roomExpirationMinutes * 60 * 1000);

          room = {
            id: reconnectCode,
            expirationTime,
            messageExpirationMinutes: 10,
            peers: [],
            destroyTimeoutId,
          };
          rooms[reconnectCode] = room;
        }

        const existingPeerIndex = room.peers.findIndex(
          (p) => p.ed25519PublicKey === ed25519PublicKey
        );
        if (existingPeerIndex !== -1) {
          const oldSocketId = room.peers[existingPeerIndex].socketId;
          room.peers[existingPeerIndex].socketId = socket.id;
          socket.join(reconnectCode);

          const otherPeer = room.peers.find((_, idx) => idx !== existingPeerIndex);
          if (otherPeer) {
            io.to(otherPeer.socketId).emit('peer-reconnected', {
              oldSocketId,
              newSocketId: socket.id,
              ed25519PublicKey,
            });
          }

          return safeAck(callback, {
            success: true,
            roomId: reconnectCode,
            expirationTime: room.expirationTime,
            messageExpirationMinutes: room.messageExpirationMinutes,
            peer: otherPeer
              ? {
                  socketId: otherPeer.socketId,
                  x25519PublicKey: otherPeer.x25519PublicKey,
                  ed25519PublicKey: otherPeer.ed25519PublicKey,
                  signature: otherPeer.signature,
                }
              : null,
          });
        }

        if (room.peers.length >= 2) {
          return safeAck(callback, {
            success: false,
            error: 'Reconnection room is already full.',
          });
        }

        room.peers.push({
          socketId: socket.id,
          x25519PublicKey,
          ed25519PublicKey,
          signature,
        });

        socket.join(reconnectCode);

        const otherPeer = room.peers.find((p) => p.socketId !== socket.id);
        if (otherPeer) {
          io.to(otherPeer.socketId).emit('peer-joined', {
            socketId: socket.id,
            x25519PublicKey,
            ed25519PublicKey,
            signature,
          });
        }

        safeAck(callback, {
          success: true,
          roomId: reconnectCode,
          expirationTime: room.expirationTime,
          messageExpirationMinutes: room.messageExpirationMinutes,
          peer: otherPeer
            ? {
                socketId: otherPeer.socketId,
                x25519PublicKey: otherPeer.x25519PublicKey,
                ed25519PublicKey: otherPeer.ed25519PublicKey,
                signature: otherPeer.signature,
              }
            : null,
        });
      } catch {
        safeAck(callback, { success: false, error: 'Internal relay error.' });
      }
    });

    // 6. Disconnect
    socket.on('disconnect', () => {
      for (const roomId in rooms) {
        const room = rooms[roomId];
        const peerIndex = room.peers.findIndex((p) => p.socketId === socket.id);

        if (peerIndex !== -1) {
          const otherPeer = room.peers.find((p) => p.socketId !== socket.id);
          if (otherPeer) {
            io.to(otherPeer.socketId).emit('peer-left', { socketId: socket.id });
          }
        }
      }
    });
  });

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok', activeRoomsCount: Object.keys(rooms).length });
  });

  return { app, server, io, rooms, reconnectableRooms, cleanupInterval };
}

if (require.main === module) {
  const { server } = createRelayServer();
  server.listen(PORT, () => {
    console.log(`Encline relay listening on port ${PORT}`);
  });
}

module.exports = {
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
};
