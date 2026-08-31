function cleanString(value) {
  if (value === undefined || value === null) {
    return null;
  }

  const normalized = String(value).trim();
  return normalized ? normalized : null;
}

function normalizeFlightRecord(record) {
  return {
    airline: cleanString(record.airline) || 'Unknown airline',
    flightNumber: cleanString(record.flightNumber) || 'Unknown flight',
    type: record.type === 'departure' ? 'departure' : 'arrival',
    airport: cleanString(record.airport) || '',
    routeAirport: cleanString(record.routeAirport) || '',
    scheduledTime: cleanString(record.scheduledTime) || '',
    actualTime: cleanString(record.actualTime),
    status: cleanString(record.status) || 'Unknown',
    terminal: cleanString(record.terminal),
    gate: cleanString(record.gate)
  };
}

function filterByFlightNumber(flights, flightNumber) {
  if (!flightNumber) {
    return flights;
  }

  const query = flightNumber.replace(/\s+/g, '').toLowerCase();
  return flights.filter((flight) =>
    flight.flightNumber.replace(/\s+/g, '').toLowerCase().includes(query)
  );
}

module.exports = {
  normalizeFlightRecord,
  filterByFlightNumber,
  cleanString
};
