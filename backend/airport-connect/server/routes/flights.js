const { MemoryCache } = require('../cache/memory-cache');
const { env } = require('../config/env');
const { fetchFlights } = require('../providers');
const { filterByFlightNumber } = require('../utils/normalize');

const cache = new MemoryCache();
const ALLOWED_MODES = new Set(['arrivals', 'departures', 'history']);

function json(response, statusCode, payload) {
  response.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type'
  });
  response.end(JSON.stringify(payload));
}

function handleCorsPreflight(response) {
  response.writeHead(204, {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Access-Control-Max-Age': '86400'
  });
  response.end();
}

function buildCacheKey(query) {
  return JSON.stringify(query);
}

function deriveAirportStatus(flights, mode) {
  const landed = flights.filter((flight) => flight.status.toLowerCase() === 'landed').length;
  const delayed = flights.filter((flight) => flight.status.toLowerCase().includes('delay')).length;
  const active = flights.filter((flight) => {
    const status = flight.status.toLowerCase();
    return status === 'scheduled' || status === 'boarding' || status === 'departed' || status === 'landed';
  }).length;

  return {
    headline: landed > 0 ? 'Flights are arriving now' : 'Monitoring current airport activity',
    detail: `${active} tracked flights, ${landed} landed, ${delayed} delayed`,
    landed,
    delayed,
    active,
    mode
  };
}

function validateQuery(searchParams) {
  const airportCode = (searchParams.get('airport') || env.airportConnectDefaultAirport || 'CAP').trim().toUpperCase();
  const mode = (searchParams.get('mode') || 'arrivals').trim().toLowerCase();
  const date = (searchParams.get('date') || new Date().toISOString().slice(0, 10)).trim();
  const flightNumber = (searchParams.get('flightNumber') || '').trim();

  if (!/^[A-Z]{3,4}$/.test(airportCode)) {
    return { error: 'airport must be a valid IATA or ICAO code' };
  }

  if (!ALLOWED_MODES.has(mode)) {
    return { error: 'mode must be one of arrivals, departures, or history' };
  }

  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    return { error: 'date must use YYYY-MM-DD format' };
  }

  return {
    value: {
      airportCode,
      mode,
      date,
      flightNumber
    }
  };
}

async function handleFlightsRequest(request, response, url) {
  const validation = validateQuery(url.searchParams);
  if (validation.error) {
    return json(response, 400, { error: validation.error });
  }

  const query = validation.value;
  const cacheKey = buildCacheKey(query);
  const cached = cache.get(cacheKey);
  if (cached) {
    return json(response, 200, { ...cached, cached: true });
  }

  try {
    const result = await fetchFlights(query);
    const filteredFlights = filterByFlightNumber(result.flights, query.flightNumber);

    const payload = {
      airport: query.airportCode,
      mode: query.mode,
      date: query.date,
      provider: result.provider,
      usedMockData: result.usedMockData,
      airportStatus: deriveAirportStatus(filteredFlights, query.mode),
      count: filteredFlights.length,
      flights: filteredFlights
    };

    cache.set(cacheKey, payload, env.cacheTtlMs);
    return json(response, 200, { ...payload, cached: false });
  } catch (error) {
    const statusCode = error.statusCode || 502;
    return json(response, statusCode, {
      error: 'Unable to load airport flight data at the moment.',
      details: error.message
    });
  }
}

module.exports = { handleCorsPreflight, handleFlightsRequest };
