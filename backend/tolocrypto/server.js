import cors from 'cors';
import dotenv from 'dotenv';
import express from 'express';
import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config();
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const app = express();
app.use(cors());
app.use(express.json({ limit: '1mb' }));

const PORT = Number(process.env.TOLOCRYPTO_PORT || 8790);
const HOST = process.env.TOLOCRYPTO_HOST || '0.0.0.0';
const DATA_FILE =
  process.env.TOLOCRYPTO_DATA_FILE ||
  path.join(__dirname, 'data', 'crypto_transactions.json');
const PARTNER_NAME = process.env.TOLOCRYPTO_PARTNER || 'Transak';
const PARTNER_API_KEY = process.env.TRANSAK_API_KEY || '';
const PARTNER_ENV = process.env.TRANSAK_ENV || 'staging';
const SEZA_FEE_RATE = Number(process.env.TOLOCRYPTO_SEZA_FEE_RATE || 0.025);
const PARTNER_FEE_RATE = Number(process.env.TOLOCRYPTO_PARTNER_FEE_RATE || 0.035);
const MOCK_BTC_USD = Number(process.env.TOLOCRYPTO_MOCK_BTC_USD || 65000);

function id(prefix) {
  return `${prefix}_${Date.now().toString(36)}_${Math.random()
    .toString(36)
    .slice(2, 10)}`;
}

function round(value, places = 2) {
  const factor = 10 ** places;
  return Math.round((Number(value) || 0) * factor) / factor;
}

function quoteFor(rawAmount, fiatCurrency = 'USD') {
  const fiatAmount = round(rawAmount);
  const feeSeza = round(fiatAmount * SEZA_FEE_RATE);
  const feePartner = round(fiatAmount * PARTNER_FEE_RATE);
  const total = round(fiatAmount + feeSeza + feePartner);
  const btcEstimate = round(fiatAmount / MOCK_BTC_USD, 8);
  return {
    cryptoType: 'BTC',
    fiatAmount,
    fiatCurrency,
    btcEstimate,
    feeSeza,
    feePartner,
    total,
    btcUsdRate: MOCK_BTC_USD,
    partnerName: PARTNER_NAME
  };
}

async function readTransactions() {
  try {
    const raw = await fs.readFile(DATA_FILE, 'utf8');
    const rows = JSON.parse(raw);
    return Array.isArray(rows) ? rows : [];
  } catch (error) {
    if (error.code === 'ENOENT') return [];
    throw error;
  }
}

async function writeTransactions(rows) {
  await fs.mkdir(path.dirname(DATA_FILE), { recursive: true });
  await fs.writeFile(DATA_FILE, JSON.stringify(rows, null, 2));
}

function partnerUrl({ walletAddress, fiatAmount, fiatCurrency, transactionId }) {
  const base =
    PARTNER_ENV === 'production'
      ? 'https://global.transak.com'
      : 'https://global-stg.transak.com';
  const url = new URL(base);
  url.searchParams.set('apiKey', PARTNER_API_KEY || 'staging-demo-key');
  url.searchParams.set('cryptoCurrencyCode', 'BTC');
  url.searchParams.set('fiatCurrency', fiatCurrency);
  url.searchParams.set('fiatAmount', String(fiatAmount));
  url.searchParams.set('walletAddress', walletAddress);
  url.searchParams.set('redirectURL', 'https://seza.cash/tolocrypto');
  url.searchParams.set('partnerOrderId', transactionId);
  return url.toString();
}

function validateWalletAddress(value) {
  const wallet = String(value || '').trim();
  if (!wallet) return 'wallet_address is required';
  if (!/^(bc1|[13])[a-zA-HJ-NP-Z0-9]{25,90}$/.test(wallet)) {
    return 'Enter a valid Bitcoin wallet address.';
  }
  return '';
}

app.get('/health', (req, res) => {
  res.json({ ok: true, service: 'tolocrypto' });
});

app.post('/api/tolocrypto/quote', (req, res) => {
  const fiatAmount = Number(req.body.fiat_amount);
  if (!Number.isFinite(fiatAmount) || fiatAmount <= 0) {
    res.status(400).json({ ok: false, error: 'fiat_amount must be greater than 0.' });
    return;
  }
  res.json({ ok: true, quote: quoteFor(fiatAmount, req.body.fiat_currency || 'USD') });
});

app.post('/api/tolocrypto/sessions', async (req, res) => {
  const vendorId = String(req.body.vendor_id || '').trim();
  const customerPhone = String(req.body.customer_phone || '').trim();
  const walletAddress = String(req.body.wallet_address || '').trim();
  const fiatCurrency = String(req.body.fiat_currency || 'USD').trim().toUpperCase();
  const fiatAmount = Number(req.body.fiat_amount);

  if (!vendorId) {
    res.status(400).json({ ok: false, error: 'vendor_id is required.' });
    return;
  }
  if (!Number.isFinite(fiatAmount) || fiatAmount <= 0) {
    res.status(400).json({ ok: false, error: 'fiat_amount must be greater than 0.' });
    return;
  }
  const walletError = validateWalletAddress(walletAddress);
  if (walletError) {
    res.status(400).json({ ok: false, error: walletError });
    return;
  }

  const now = new Date().toISOString();
  const quote = quoteFor(fiatAmount, fiatCurrency);
  const transactionId = id('tc');
  const partnerTransactionId = id('partner');
  const row = {
    id: transactionId,
    vendor_id: vendorId,
    customer_phone: customerPhone,
    crypto_type: 'BTC',
    fiat_amount: quote.fiatAmount,
    fiat_currency: quote.fiatCurrency,
    btc_estimate: quote.btcEstimate,
    wallet_address: walletAddress,
    partner_name: PARTNER_NAME,
    partner_transaction_id: partnerTransactionId,
    fee_seza: quote.feeSeza,
    fee_partner: quote.feePartner,
    status: 'pending',
    created_at: now,
    updated_at: now
  };

  const rows = await readTransactions();
  rows.unshift(row);
  await writeTransactions(rows);

  res.status(201).json({
    ok: true,
    transaction: row,
    partnerSessionUrl: partnerUrl({
      walletAddress,
      fiatAmount: quote.fiatAmount,
      fiatCurrency: quote.fiatCurrency,
      transactionId
    }),
    compliance: {
      custody: false,
      exchange: false,
      kycProvider: PARTNER_NAME,
      message: `${PARTNER_NAME} handles KYC/AML and crypto delivery. Seza records the POS order only.`
    }
  });
});

app.get('/api/tolocrypto/transactions/:id', async (req, res) => {
  const rows = await readTransactions();
  const found = rows.find((row) => row.id === req.params.id);
  if (!found) {
    res.status(404).json({ ok: false, error: 'Transaction not found.' });
    return;
  }
  res.json({ ok: true, transaction: found });
});

app.post('/api/tolocrypto/webhooks/partner', async (req, res) => {
  const transactionId = String(req.body.partnerOrderId || req.body.id || '').trim();
  const status = String(req.body.status || 'pending').trim().toLowerCase();
  const rows = await readTransactions();
  const index = rows.findIndex((row) => row.id === transactionId);
  if (index === -1) {
    res.status(404).json({ ok: false, error: 'Transaction not found.' });
    return;
  }
  rows[index] = {
    ...rows[index],
    status,
    partner_transaction_id:
      String(req.body.partnerTransactionId || '').trim() ||
      rows[index].partner_transaction_id,
    updated_at: new Date().toISOString()
  };
  await writeTransactions(rows);
  res.json({ ok: true, transaction: rows[index] });
});

app.listen(PORT, HOST, () => {
  console.log(`Tolocrypto backend listening on http://${HOST}:${PORT}`);
});
