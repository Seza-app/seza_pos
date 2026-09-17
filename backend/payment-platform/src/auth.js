'use strict';

const crypto = require('crypto');
const { Roles } = require('./access');
const validRoles = new Set(Object.values(Roles));

// Compact HMAC bearer token for the service boundary. Tokens are issued by a
// server-controlled identity service; request bodies and arbitrary headers are
// never treated as identity claims.
function verifyBearer(header, secret) {
  if (!secret) throw forbidden('Authentication is not configured.');
  const token = String(header || '').replace(/^Bearer\s+/i, '');
  const [payload, signature] = token.split('.');
  if (!payload || !signature || token.split('.').length !== 2) throw forbidden('Authentication required.');
  const expected = crypto.createHmac('sha256', secret).update(payload).digest('base64url');
  if (signature.length !== expected.length || !crypto.timingSafeEqual(Buffer.from(signature), Buffer.from(expected))) throw forbidden('Invalid authentication.');
  let claims;
  try { claims = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')); } catch (_) { throw forbidden('Invalid authentication.'); }
  if (!claims.sub || !Array.isArray(claims.roles) || !claims.roles.every((role) => validRoles.has(role))) throw forbidden('Invalid authentication claims.');
  return Object.freeze({ subject: String(claims.sub), roles: claims.roles, merchantIds: Array.isArray(claims.merchantIds) ? claims.merchantIds.map(String) : [] });
}
function forbidden(message) { const error = new Error(message); error.code = 'UNAUTHENTICATED'; error.statusCode = 401; return error; }
module.exports = { verifyBearer };
