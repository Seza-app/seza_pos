const { getEsimPlans, purchaseEsim } = require('../providers/esim');

function json(response, statusCode, payload) {
  response.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store'
  });
  response.end(JSON.stringify(payload));
}

async function readJsonBody(request) {
  return new Promise((resolve, reject) => {
    let body = '';

    request.on('data', (chunk) => {
      body += chunk;
      if (body.length > 1024 * 32) {
        reject(new Error('Request body too large'));
      }
    });

    request.on('end', () => {
      if (!body) {
        resolve({});
        return;
      }

      try {
        resolve(JSON.parse(body));
      } catch (error) {
        reject(new Error('Invalid JSON body'));
      }
    });

    request.on('error', reject);
  });
}

function validatePurchase(body) {
  if (!body.planId) {
    return 'planId is required';
  }

  if (body.customerEmail && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(body.customerEmail)) {
    return 'customerEmail must be a valid email';
  }

  return null;
}

async function handleEsimPurchaseRequest(request, response) {
  try {
    const body = await readJsonBody(request);
    const error = validatePurchase(body);

    if (error) {
      return json(response, 400, { error });
    }

    const activation = await purchaseEsim(body);
    return json(response, 200, activation);
  } catch (error) {
    return json(response, error.statusCode || 500, {
      error: 'Unable to complete eSIM purchase.',
      details: error.message
    });
  }
}

function handleEsimPlansRequest(response) {
  return json(response, 200, {
    provider: 'mock',
    plans: getEsimPlans()
  });
}

function handleAiraloConfigRequest(response) {
  return json(response, 200, {
    ok: true,
    provider: 'mock',
    defaultLang: 'en'
  });
}

function handleAiraloCountriesRequest(response) {
  return json(response, 200, {
    ok: true,
    provider: 'mock',
    data: [
      { code: 'HT', name: 'Haiti' },
      { code: 'US', name: 'United States' },
      { code: 'DO', name: 'Dominican Republic' },
      { code: 'CA', name: 'Canada' },
      { code: 'FR', name: 'France' },
      { code: 'GB', name: 'United Kingdom' },
      { code: 'JP', name: 'Japan' }
    ]
  });
}

function countryNameForCode(code) {
  const names = {
    HT: 'Haiti',
    US: 'United States',
    DO: 'Dominican Republic',
    CA: 'Canada',
    FR: 'France',
    GB: 'United Kingdom',
    JP: 'Japan'
  };
  return names[code] || code || 'Haiti';
}

function mockAiraloPackages(countryCode) {
  const code = (countryCode || 'HT').toString().trim().toUpperCase() || 'HT';
  const country = countryNameForCode(code);
  const prefix = code.toLowerCase();
  return [
    {
      id: `${prefix}-1gb-7d`,
      slug: `${prefix}-1gb-7d`,
      type: 'local',
      title: `${country} 1GB`,
      data: '1 GB',
      day: 7,
      price: 5,
      currency: 'USD'
    },
    {
      id: `${prefix}-3gb-15d`,
      slug: `${prefix}-3gb-15d`,
      type: 'local',
      title: `${country} 3GB`,
      data: '3 GB',
      day: 15,
      price: 10,
      currency: 'USD'
    },
    {
      id: `${prefix}-5gb-30d`,
      slug: `${prefix}-5gb-30d`,
      type: 'local',
      title: `${country} 5GB`,
      data: '5 GB',
      day: 30,
      price: 16,
      currency: 'USD'
    }
  ];
}

function handleAiraloPackagesRequest(response, requestUrl) {
  const countryCode =
    requestUrl.searchParams.get('countryCode') ||
    requestUrl.searchParams.get('country') ||
    'HT';
  const code = countryCode.toString().trim().toUpperCase() || 'HT';
  const country = countryNameForCode(code);
  return json(response, 200, {
    ok: true,
    provider: 'mock',
    data: [
      {
        country_code: code,
        title: country,
        operators: [
          {
            title: 'Seza Local eSIM',
            network: 'Local LTE/5G',
            packages: mockAiraloPackages(code)
          }
        ]
      }
    ]
  });
}

async function handleAiraloOrderRequest(request, response) {
  try {
    const body = await readJsonBody(request);
    const packageId = (body.packageId || body.package_id || '').toString().trim();
    if (!packageId) {
      return json(response, 400, { ok: false, error: 'packageId is required' });
    }

    const orderId = `LOCAL-AIRALO-${Date.now().toString(36).toUpperCase()}`;
    const iccid = `890000${Date.now().toString().slice(-12)}`;
    const matchingId = orderId.replace(/[^A-Z0-9]/g, '');
    const lpa = `LPA:1$seza.local$${matchingId}`;

    return json(response, 200, {
      ok: true,
      provider: 'mock',
      data: {
        id: orderId,
        status: 'completed',
        package_id: packageId,
        total_price: 0,
        currency: 'USD',
        sims: [
          {
            iccid,
            lpa,
            matching_id: matchingId,
            qrcode_url: ''
          }
        ],
        manual_installation: {
          lpa,
          matching_id: matchingId
        }
      }
    });
  } catch (error) {
    return json(response, 400, {
      ok: false,
      error: error.message || 'Unable to create local eSIM order.'
    });
  }
}

function handleAiraloInstructionsRequest(response) {
  return json(response, 200, {
    ok: true,
    provider: 'mock',
    data: {
      steps: [
        'Open Settings on the customer phone.',
        'Choose Cellular or Mobile Data.',
        'Choose Add eSIM.',
        'Use the manual LPA details from the receipt.'
      ]
    }
  });
}

module.exports = {
  handleAiraloConfigRequest,
  handleAiraloCountriesRequest,
  handleAiraloInstructionsRequest,
  handleAiraloOrderRequest,
  handleAiraloPackagesRequest,
  handleEsimPurchaseRequest,
  handleEsimPlansRequest
};
