async function getAeroDataBoxFlights() {
  const error = new Error(
    'AeroDataBox is scaffolded but not enabled in this repo yet. Add a verified endpoint mapping before selecting FLIGHT_PROVIDER=aerodatabox.'
  );
  error.statusCode = 501;
  throw error;
}

module.exports = { getAeroDataBoxFlights };
