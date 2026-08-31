const { env } = require('../config/env');
const { getMockFlights } = require('./mock');
const { getAviationstackFlights } = require('./aviationstack');
const { getAeroDataBoxFlights } = require('./aerodatabox');
const { getAeroApiFlights } = require('./aeroapi');

function resolveConfiguredProvider() {
  if (env.flightProvider === 'mock') {
    return 'mock';
  }

  if (env.flightProvider === 'aviationstack') {
    return env.aviationstackApiKey ? 'aviationstack' : 'mock';
  }

  if (env.flightProvider === 'aerodatabox') {
    return env.aerodataboxApiKey ? 'aerodatabox' : 'mock';
  }

  if (env.flightProvider === 'aeroapi') {
    return env.aeroapiApiKey ? 'aeroapi' : 'mock';
  }

  return 'mock';
}

async function fetchFlights(query) {
  const provider = resolveConfiguredProvider();

  if (provider === 'aviationstack') {
    try {
      return {
        provider,
        usedMockData: false,
        flights: await getAviationstackFlights({
          ...query,
          apiKey: env.aviationstackApiKey
        })
      };
    } catch (error) {
      return {
        provider,
        usedMockData: true,
        fallbackReason: error.message || 'Live provider unavailable',
        flights: getMockFlights(query)
      };
    }
  }

  if (provider === 'aerodatabox') {
    return {
      provider,
      usedMockData: false,
      flights: await getAeroDataBoxFlights({
        ...query,
        apiKey: env.aerodataboxApiKey,
        apiHost: env.aerodataboxApiHost
      })
    };
  }

  if (provider === 'aeroapi') {
    return {
      provider,
      usedMockData: false,
      flights: await getAeroApiFlights({
        ...query,
        apiKey: env.aeroapiApiKey
      })
    };
  }

  return {
    provider: 'mock',
    usedMockData: true,
    flights: getMockFlights(query)
  };
}

module.exports = { fetchFlights, resolveConfiguredProvider };
