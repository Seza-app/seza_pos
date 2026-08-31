const fs = require('fs');
const path = require('path');

function loadDotEnv() {
  const envPaths = [
    path.join(process.cwd(), '.env'),
    path.resolve(__dirname, '../../../..', '.env')
  ];

  for (const envPath of envPaths) {
    if (!fs.existsSync(envPath)) {
      continue;
    }

    const contents = fs.readFileSync(envPath, 'utf8');
    for (const rawLine of contents.split(/\r?\n/)) {
      const line = rawLine.trim();
      if (!line || line.startsWith('#')) {
        continue;
      }

      const separatorIndex = line.indexOf('=');
      if (separatorIndex === -1) {
        continue;
      }

      const key = line.slice(0, separatorIndex).trim();
      const value = line.slice(separatorIndex + 1).trim().replace(/^['"]|['"]$/g, '');

      if (!(key in process.env)) {
        process.env[key] = value;
      }
    }
  }
}

loadDotEnv();

function toNumber(value, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

function firstEnv(...keys) {
  for (const key of keys) {
    const value = process.env[key];
    if (value !== undefined && value !== null && String(value).trim() !== '') {
      return value;
    }
  }
  return '';
}

const env = {
  port: toNumber(process.env.AIRPORT_CONNECT_PORT || process.env.PORT, 3000),
  host: process.env.AIRPORT_CONNECT_HOST || process.env.HOST || '127.0.0.1',
  flightProvider: (process.env.FLIGHT_PROVIDER || 'mock').toLowerCase(),
  esimProvider: (process.env.ESIM_PROVIDER || 'mock').toLowerCase(),
  cacheTtlMs: toNumber(process.env.FLIGHT_CACHE_TTL_MS, 5 * 60 * 1000),
  aviationstackApiKey: process.env.AVIATIONSTACK_API_KEY || '',
  aerodataboxApiKey: process.env.AERODATABOX_API_KEY || '',
  aerodataboxApiHost: process.env.AERODATABOX_API_HOST || 'aerodatabox.p.rapidapi.com',
  aeroapiApiKey: process.env.AEROAPI_API_KEY || '',
  // Seza POS uses the same backend Airalo credential as the Seza app.
  // Keep Airalo secrets on the server only; the Flutter app calls Seza APIs.
  airaloApiKey: firstEnv('AIRALO_API_KEY', 'SEZA_APP_AIRALO_API_KEY', 'SEZA_POS_AIRALO_API_KEY'),
  airaloClientId: firstEnv('AIRALO_CLIENT_ID', 'SEZA_APP_AIRALO_CLIENT_ID', 'SEZA_POS_AIRALO_CLIENT_ID'),
  airaloClientSecret: firstEnv('AIRALO_CLIENT_SECRET', 'SEZA_APP_AIRALO_CLIENT_SECRET', 'SEZA_POS_AIRALO_CLIENT_SECRET'),
  airaloEnv: (firstEnv('AIRALO_ENV', 'SEZA_APP_AIRALO_ENV', 'SEZA_POS_AIRALO_ENV') || 'sandbox').toLowerCase(),
  airportConnectDefaultAirport: process.env.AIRPORT_CONNECT_DEFAULT_AIRPORT || 'CAP'
};

module.exports = { env };
