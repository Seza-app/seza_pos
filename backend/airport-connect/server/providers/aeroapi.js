async function getAeroApiFlights() {
  const error = new Error(
    'FlightAware AeroAPI is scaffolded but not enabled in this repo yet. Add a verified response mapper before selecting FLIGHT_PROVIDER=aeroapi.'
  );
  error.statusCode = 501;
  throw error;
}

module.exports = { getAeroApiFlights };
