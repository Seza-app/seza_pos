const { normalizeFlightRecord } = require('../utils/normalize');

function isoAt(date, time) {
  return `${date}T${time}:00-04:00`;
}

function shiftMinutes(isoString, minutes) {
  const date = new Date(isoString);
  date.setMinutes(date.getMinutes() + minutes);
  return date.toISOString();
}

function getMockFlights({ airportCode, mode, date }) {
  const airport = (airportCode || 'CAP').toUpperCase();
  const flightSets = {
    CAP: [
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 203',
        type: 'arrival',
        airport: 'CAP',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '08:20'),
        actualTime: shiftMinutes(isoAt(date, '08:20'), 9),
        status: 'Landed',
        terminal: 'Main',
        gate: 'A2'
      },
      {
        airline: 'American Airlines',
        flightNumber: 'AA 8197',
        type: 'arrival',
        airport: 'CAP',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '11:05'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'Main',
        gate: 'B1'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 204',
        type: 'departure',
        airport: 'CAP',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '09:10'),
        actualTime: shiftMinutes(isoAt(date, '09:10'), 14),
        status: 'Departed',
        terminal: 'Main',
        gate: 'A4'
      },
      {
        airline: 'IBC Airways',
        flightNumber: 'II 117',
        type: 'departure',
        airport: 'CAP',
        routeAirport: 'Providenciales (PLS)',
        scheduledTime: isoAt(date, '14:45'),
        actualTime: null,
        status: 'Boarding',
        terminal: 'Cargo/Regional',
        gate: 'C1'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 189',
        type: 'arrival',
        airport: 'CAP',
        routeAirport: 'Santo Domingo (SDQ)',
        scheduledTime: isoAt(date, '16:30'),
        actualTime: shiftMinutes(isoAt(date, '16:30'), -3),
        status: 'Landed',
        terminal: 'Main',
        gate: null
      },
      {
        airline: 'American Airlines',
        flightNumber: 'AA 8198',
        type: 'departure',
        airport: 'CAP',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '17:50'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'Main',
        gate: 'B3'
      }
    ],
    PAP: [
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 101',
        type: 'arrival',
        airport: 'PAP',
        routeAirport: 'Cap-Haitien (CAP)',
        scheduledTime: isoAt(date, '07:55'),
        actualTime: shiftMinutes(isoAt(date, '07:55'), 6),
        status: 'Landed',
        terminal: 'North',
        gate: 'D2'
      },
      {
        airline: 'IBC Airways',
        flightNumber: 'II 301',
        type: 'arrival',
        airport: 'PAP',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '12:10'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'International',
        gate: 'E4'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 102',
        type: 'departure',
        airport: 'PAP',
        routeAirport: 'Cap-Haitien (CAP)',
        scheduledTime: isoAt(date, '09:00'),
        actualTime: shiftMinutes(isoAt(date, '09:00'), 11),
        status: 'Departed',
        terminal: 'North',
        gate: 'D5'
      },
      {
        airline: 'Amerijet',
        flightNumber: 'M6 808',
        type: 'departure',
        airport: 'PAP',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '15:25'),
        actualTime: null,
        status: 'Delayed',
        terminal: 'Cargo',
        gate: 'C2'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 141',
        type: 'departure',
        airport: 'PAP',
        routeAirport: 'Aux Cayes (CYA)',
        scheduledTime: isoAt(date, '18:15'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'Domestic',
        gate: 'B6'
      }
    ],
    CYA: [
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 141',
        type: 'arrival',
        airport: 'CYA',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '10:35'),
        actualTime: shiftMinutes(isoAt(date, '10:35'), 4),
        status: 'Landed',
        terminal: 'Main',
        gate: 'A1'
      },
      {
        airline: 'IBC Airways',
        flightNumber: 'II 610',
        type: 'arrival',
        airport: 'CYA',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '13:05'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'Regional',
        gate: 'B2'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 142',
        type: 'departure',
        airport: 'CYA',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '11:45'),
        actualTime: shiftMinutes(isoAt(date, '11:45'), 12),
        status: 'Departed',
        terminal: 'Main',
        gate: 'A3'
      },
      {
        airline: 'IBC Airways',
        flightNumber: 'II 611',
        type: 'departure',
        airport: 'CYA',
        routeAirport: 'Miami (MIA)',
        scheduledTime: isoAt(date, '16:20'),
        actualTime: null,
        status: 'Boarding',
        terminal: 'Regional',
        gate: 'B4'
      }
    ],
    JAK: [
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 321',
        type: 'arrival',
        airport: 'JAK',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '09:25'),
        actualTime: shiftMinutes(isoAt(date, '09:25'), 7),
        status: 'Landed',
        terminal: 'Main',
        gate: 'A1'
      },
      {
        airline: 'Tortug Air',
        flightNumber: 'TR 208',
        type: 'arrival',
        airport: 'JAK',
        routeAirport: 'Cap-Haitien (CAP)',
        scheduledTime: isoAt(date, '12:40'),
        actualTime: null,
        status: 'Scheduled',
        terminal: 'Regional',
        gate: 'B1'
      },
      {
        airline: 'Sunrise Airways',
        flightNumber: 'S6 322',
        type: 'departure',
        airport: 'JAK',
        routeAirport: 'Port-au-Prince (PAP)',
        scheduledTime: isoAt(date, '10:15'),
        actualTime: shiftMinutes(isoAt(date, '10:15'), 10),
        status: 'Departed',
        terminal: 'Main',
        gate: 'A3'
      },
      {
        airline: 'Tortug Air',
        flightNumber: 'TR 209',
        type: 'departure',
        airport: 'JAK',
        routeAirport: 'Cap-Haitien (CAP)',
        scheduledTime: isoAt(date, '17:35'),
        actualTime: null,
        status: 'Boarding',
        terminal: 'Regional',
        gate: 'B2'
      }
    ]
  };
  const seedFlights = flightSets[airport] || flightSets.CAP;

  const filtered = mode === 'history'
    ? seedFlights
    : seedFlights.filter((flight) => flight.type === mode.slice(0, -1));

  return filtered.map(normalizeFlightRecord);
}

module.exports = { getMockFlights };
