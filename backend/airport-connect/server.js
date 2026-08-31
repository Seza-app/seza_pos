const fs = require('fs');
const path = require('path');
const http = require('http');
const { env } = require('./server/config/env');
const { handleCorsPreflight, handleFlightsRequest } = require('./server/routes/flights');
const {
  handleAiraloConfigRequest,
  handleAiraloCountriesRequest,
  handleAiraloInstructionsRequest,
  handleAiraloOrderRequest,
  handleAiraloPackagesRequest,
  handleEsimPurchaseRequest,
  handleEsimPlansRequest
} = require('./server/routes/esim');

// The kiosk can be served from a compiled Flutter web directory while this
// service continues to provide its local flight-board endpoints.
const rootDir = path.resolve(process.env.AIRPORT_KIOSK_STATIC_ROOT || process.cwd());

function contentTypeFor(filePath) {
  const extension = path.extname(filePath).toLowerCase();
  if (extension === '.html') return 'text/html; charset=utf-8';
  if (extension === '.css') return 'text/css; charset=utf-8';
  if (extension === '.js') return 'application/javascript; charset=utf-8';
  if (extension === '.json') return 'application/json; charset=utf-8';
  if (extension === '.svg') return 'image/svg+xml';
  if (extension === '.png') return 'image/png';
  if (extension === '.jpg' || extension === '.jpeg') return 'image/jpeg';
  if (extension === '.webp') return 'image/webp';
  if (extension === '.gif') return 'image/gif';
  return 'application/octet-stream';
}

function resolveStaticPath(urlPathname) {
  if (urlPathname === '/') {
    return path.join(rootDir, 'index.html');
  }

  if (urlPathname === '/airport-connect') {
    return path.join(rootDir, 'airport-connect.html');
  }

  const decodedPath = decodeURIComponent(urlPathname);
  const candidatePath = path.resolve(rootDir, `.${decodedPath}`);

  if (!candidatePath.startsWith(rootDir)) {
    return null;
  }

  return candidatePath;
}

function serveStaticFile(response, filePath) {
  if (!filePath) {
    response.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8' });
    response.end('Forbidden');
    return;
  }

  fs.readFile(filePath, (error, contents) => {
    if (error) {
      response.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
      response.end('Not found');
      return;
    }

    response.writeHead(200, { 'Content-Type': contentTypeFor(filePath) });
    response.end(contents);
  });
}

const server = http.createServer(async (request, response) => {
  const requestUrl = new URL(request.url, `http://${request.headers.host}`);
  console.log(`${new Date().toISOString()} ${request.method} ${requestUrl.pathname}${requestUrl.search}`);

  if (request.method === 'OPTIONS' && (requestUrl.pathname === '/api/flights' || requestUrl.pathname === '/api/airport-connect/flights')) {
    return handleCorsPreflight(response);
  }

  if (request.method === 'GET' && (requestUrl.pathname === '/api/flights' || requestUrl.pathname === '/api/airport-connect/flights')) {
    return handleFlightsRequest(request, response, requestUrl);
  }

  if (request.method === 'GET' && requestUrl.pathname === '/api/esim/plans') {
    return handleEsimPlansRequest(response);
  }

  if (request.method === 'GET' && requestUrl.pathname === '/api/esim/airalo/config') {
    return handleAiraloConfigRequest(response);
  }

  if (request.method === 'GET' && requestUrl.pathname === '/api/esim/airalo/countries') {
    return handleAiraloCountriesRequest(response);
  }

  if (request.method === 'GET' && requestUrl.pathname === '/api/esim/airalo/packages') {
    return handleAiraloPackagesRequest(response, requestUrl);
  }

  if (request.method === 'POST' && requestUrl.pathname === '/api/esim/airalo/orders') {
    return handleAiraloOrderRequest(request, response);
  }

  if (request.method === 'GET' && /^\/api\/esim\/airalo\/sims\/[^/]+\/instructions$/.test(requestUrl.pathname)) {
    return handleAiraloInstructionsRequest(response);
  }

  if (request.method === 'POST' && requestUrl.pathname === '/api/esim/purchase') {
    return handleEsimPurchaseRequest(request, response);
  }

  if (request.method !== 'GET' && request.method !== 'HEAD') {
    response.writeHead(405, { 'Content-Type': 'text/plain; charset=utf-8' });
    response.end('Method not allowed');
    return;
  }

  const staticPath = resolveStaticPath(requestUrl.pathname);
  serveStaticFile(response, staticPath);
});

server.listen(env.port, env.host, () => {
  console.log(
    `Sezarea Airport Connect service listening on http://${env.host}:${env.port}`
  );
});
