const crypto = require('crypto');
const { env } = require('../config/env');
const { generatePseudoQrDataUrl } = require('../utils/qr');

const PLAN_CATALOG = [
  { id: 'haiti-3gb', name: '3GB Traveler', capacity: '3GB', priceUsd: 9, validityDays: 7 },
  { id: 'haiti-5gb', name: '5GB Traveler', capacity: '5GB', priceUsd: 14, validityDays: 15 },
  { id: 'haiti-10gb', name: '10GB Traveler', capacity: '10GB', priceUsd: 24, validityDays: 30 }
];

function getEsimPlans() {
  return PLAN_CATALOG;
}

function resolveEsimProvider() {
  if (
    env.esimProvider === 'airalo' &&
    (env.airaloApiKey || (env.airaloClientId && env.airaloClientSecret))
  ) {
    return 'airalo';
  }

  return 'mock';
}

function createMockActivation(plan, purchase) {
  const activationCode = `LPA:1$SEZA-${crypto.randomUUID().slice(0, 8).toUpperCase()}$${purchase.reference}`;
  return {
    provider: 'mock',
    usedMockData: true,
    purchaseId: purchase.reference,
    status: 'processing',
    activationCode,
    qrCodeDataUrl: generatePseudoQrDataUrl(activationCode),
    instructions: [
      'Open Settings on your phone.',
      'Choose Cellular or Mobile Data, then Add eSIM.',
      'Scan the QR code or paste the activation code manually.',
      'Keep Seza eSIM set for data once activation turns active.'
    ],
    plan: {
      id: plan.id,
      name: plan.name,
      capacity: plan.capacity,
      priceUsd: plan.priceUsd,
      validityDays: plan.validityDays
    }
  };
}

async function purchaseEsim({ planId, customerName, customerEmail, flightContext }) {
  const plan = PLAN_CATALOG.find((entry) => entry.id === planId);
  if (!plan) {
    const error = new Error('Unknown eSIM plan');
    error.statusCode = 400;
    throw error;
  }

  const provider = resolveEsimProvider();
  const reference = `SEZA-${Date.now().toString(36).toUpperCase()}`;
  const purchase = {
    reference,
    customerName: customerName || 'Traveler',
    customerEmail: customerEmail || null,
    flightContext: flightContext || null
  };

  if (provider === 'airalo') {
    const error = new Error('Airalo integration is configured as a future provider in this repo. Mock purchase flow remains active until a verified API mapper is added.');
    error.statusCode = 501;
    throw error;
  }

  return createMockActivation(plan, purchase);
}

module.exports = { getEsimPlans, purchaseEsim };
