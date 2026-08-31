const { fetchJson } = require('../utils/http');
const { cleanString, normalizeFlightRecord } = require('../utils/normalize');

function toInternalFlight(item, type, airportCode) {
  const departure = item.departure || {};
  const arrival = item.arrival || {};
  const routeAirport = type === 'arrival' ? departure.airport || departure.iata : arrival.airport || arrival.iata;
  const scheduleSource = type === 'arrival' ? arrival : departure;

  return normalizeFlightRecord({
    airline: item.airline && (item.airline.name || item.airline.iata || item.airline.icao),
    flightNumber:
      cleanString(item.flight && item.flight.iata) ||
      cleanString(item.flight && item.flight.icao) ||
      cleanString(item.flight && item.flight.number),
    type,
    airport: airportCode,
    routeAirport,
    scheduledTime: scheduleSource.scheduled,
    actualTime: scheduleSource.actual || scheduleSource.estimated || null,
    status: item.flight_status,
    terminal: scheduleSource.terminal || null,
    gate: scheduleSource.gate || null
  });
}

async function requestFlights(apiKey, params) {
  const url = new URL('https://api.aviationstack.com/v1/flights');
  url.searchParams.set('access_key', apiKey);

  Object.entries(params).forEach(([key, value]) => {
    if (value) {
      url.searchParams.set(key, value);
    }
  });

  const payload = await fetchJson(url);
  if (payload && payload.error) {
    const error = new Error(payload.error.message || 'Aviationstack request failed');
    error.statusCode = 502;
    error.payload = payload.error;
    throw error;
  }

  return Array.isArray(payload?.data) ? payload.data : [];
}

async function getAviationstackFlights({ airportCode, mode, date, flightNumber, apiKey }) {
  if (!apiKey) {
    throw new Error('AVIATIONSTACK_API_KEY is missing');
  }

  const airport = airportCode.toUpperCase();

  if (mode === 'arrivals') {
    const data = await requestFlights(apiKey, {
      arr_iata: airport,
      flight_date: date,
      flight_number: flightNumber || ''
    });
    return data.map((item) => toInternalFlight(item, 'arrival', airport));
  }

  if (mode === 'departures') {
    const data = await requestFlights(apiKey, {
      dep_iata: airport,
      flight_date: date,
      flight_number: flightNumber || ''
    });
    return data.map((item) => toInternalFlight(item, 'departure', airport));
  }

  const [arrivals, departures] = await Promise.all([
    requestFlights(apiKey, {
      arr_iata: airport,
      flight_date: date,
      flight_number: flightNumber || ''
    }),
    requestFlights(apiKey, {
      dep_iata: airport,
      flight_date: date,
      flight_number: flightNumber || ''
    })
  ]);

  return [
    ...arrivals.map((item) => toInternalFlight(item, 'arrival', airport)),
    ...departures.map((item) => toInternalFlight(item, 'departure', airport))
  ];
}

module.exports = { getAviationstackFlights };
