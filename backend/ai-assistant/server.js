import cors from 'cors';
import dotenv from 'dotenv';
import express from 'express';
import fs from 'fs/promises';
import OpenAI from 'openai';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

dotenv.config();
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const PORT = Number(process.env.AI_ASSISTANT_PORT || process.env.PORT || 8787);
const MODEL = process.env.OPENAI_MODEL || 'gpt-5-mini';
const SALES_DATA_FILE = process.env.SALES_DATA_FILE;
const RESPONSE_FORMAT = (process.env.AI_RESPONSE_FORMAT || 'json_schema')
  .toLowerCase()
  .trim();
const DEFAULT_RECEIPTS_FILE = path.resolve(
  __dirname,
  '../receipts-api/data/electronic_receipts.json',
);
const RECEIPTS_FILE = process.env.RECEIPTS_FILE || DEFAULT_RECEIPTS_FILE;
const FALLBACK_TOTAL = Number(process.env.SALES_TOTAL_TODAY || 0);
const FALLBACK_TX = Number(process.env.SALES_TX_COUNT || 0);

const app = express();
app.use(express.json({ limit: '1mb' }));

const allowedOrigins = (process.env.ALLOWED_ORIGINS || '')
  .split(',')
  .map((value) => value.trim())
  .filter(Boolean);

app.use(
  cors({
    origin(origin, callback) {
      if (!origin || allowedOrigins.length === 0) {
        callback(null, true);
        return;
      }
      if (allowedOrigins.includes(origin)) {
        callback(null, true);
        return;
      }
      callback(new Error('Origin not allowed by CORS'));
    },
  }),
);

const client = process.env.OPENAI_API_KEY
  ? new OpenAI({ apiKey: process.env.OPENAI_API_KEY })
  : null;

app.get('/health', (req, res) => {
  res.json({ ok: true });
});

const LANGUAGE_LABELS = {
  ht: 'Haitian Creole (Kreyol Ayisyen)',
  fr: 'French',
  en: 'English',
};

const RESPONSE_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  properties: {
    answer: { type: 'string' },
  },
  required: ['answer'],
};

function normalizeLanguage(value) {
  if (!value || typeof value !== 'string') return null;
  const cleaned = value.toLowerCase().trim();
  if (cleaned.length >= 2) return cleaned.slice(0, 2);
  return null;
}

function resolveLanguage({ language, locale, acceptLanguage }) {
  const direct = normalizeLanguage(language);
  if (direct && LANGUAGE_LABELS[direct]) return direct;

  const fromLocale = normalizeLanguage(locale);
  if (fromLocale && LANGUAGE_LABELS[fromLocale]) return fromLocale;

  if (acceptLanguage && typeof acceptLanguage === 'string') {
    const first = acceptLanguage.split(',')[0];
    const parsed = normalizeLanguage(first);
    if (parsed && LANGUAGE_LABELS[parsed]) return parsed;
  }

  return 'fr';
}

function parseDate(value) {
  if (typeof value === 'number' && Number.isFinite(value)) {
    return new Date(value > 1000000000000 ? value : value * 1000);
  }
  if (typeof value === 'string' && value.trim().length > 0) {
    const parsed = new Date(value);
    if (!Number.isNaN(parsed.getTime())) return parsed;
  }
  return null;
}

function extractAmount(entry) {
  const candidates = [
    entry.clientAmountHTG,
    entry.amountReceivedHTG,
    entry.amountSentHTG,
    entry.amountHTG,
    entry.amount_htg,
    entry.amount,
    entry.totalHTG,
    entry.total,
    entry.value,
  ];
  for (const v of candidates) {
    const num = Number(v);
    if (Number.isFinite(num)) return num;
  }
  return 0;
}

function extractDate(entry) {
  return (
    parseDate(entry.createdAt) ||
    parseDate(entry.created_at) ||
    parseDate(entry.timestamp) ||
    parseDate(entry.created_ts) ||
    parseDate(entry.date)
  );
}

function matchesMerchant(entry, { resellerId, merchantId }) {
  const resId = entry.resellerId || entry.reseller_id || entry.reseller;
  const merId = entry.merchantId || entry.merchant_id || entry.merchant;
  if (resellerId && resId && String(resId) !== String(resellerId)) return false;
  if (merchantId && merId && String(merId) !== String(merchantId)) return false;
  return true;
}

async function loadJsonFile(filePath) {
  try {
    const raw = await fs.readFile(filePath, 'utf8');
    return JSON.parse(raw);
  } catch (_) {
    return null;
  }
}

async function loadMerchantSalesSummary({ resellerId, merchantId }) {
  const now = new Date();
  const start = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const end = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);

  let total = 0;
  let count = 0;
  let source = 'fallback';

  if (SALES_DATA_FILE) {
    const parsed = await loadJsonFile(path.resolve(SALES_DATA_FILE));
    const list = Array.isArray(parsed)
      ? parsed
      : parsed?.sales || parsed?.transactions || parsed?.items || [];

    if (Array.isArray(list)) {
      for (const entry of list) {
        if (!entry || typeof entry !== 'object') continue;
        if (!matchesMerchant(entry, { resellerId, merchantId })) continue;
        const when = extractDate(entry);
        if (!when || when < start || when >= end) continue;
        total += extractAmount(entry);
        count += 1;
      }
      source = 'file';
    }
  } else {
    const store = await loadJsonFile(RECEIPTS_FILE);
    if (store && typeof store === 'object') {
      for (const receipt of Object.values(store)) {
        if (!receipt || typeof receipt !== 'object') continue;
        if (!matchesMerchant(receipt, { resellerId, merchantId })) continue;
        const when = extractDate(receipt);
        if (!when || when < start || when >= end) continue;
        total += extractAmount(receipt);
        count += 1;
      }
      source = 'receipts';
    }
  }

  if (source === 'fallback') {
    total = FALLBACK_TOTAL;
    count = FALLBACK_TX;
  }

  return {
    totalSalesHTG: Number(total.toFixed(2)),
    transactionsCount: count,
    currency: 'HTG',
    periodStart: start.toISOString(),
    periodEnd: end.toISOString(),
    source,
  };
}

function buildSystemPrompt({ salesSummary, languageLabel, jsonMode }) {
  const lines = [
    'You are SezaPay POS Assistant.',
    `Reply in ${languageLabel}.`,
    'Use only the provided sales summary.',
    'If data is missing or the question is outside the summary, say you do not have that data.',
    'Keep the answer short (1-2 sentences).',
    ...(jsonMode
      ? ['Return a JSON object with the key "answer".']
      : []),
    '',
    'Sales summary (today):',
    `- totalSalesHTG: ${salesSummary.totalSalesHTG}`,
    `- transactionsCount: ${salesSummary.transactionsCount}`,
    `- currency: ${salesSummary.currency}`,
    `- periodStart: ${salesSummary.periodStart}`,
    `- periodEnd: ${salesSummary.periodEnd}`,
  ];
  return lines.join('\n');
}

function buildTextFormat() {
  if (RESPONSE_FORMAT === 'json_schema') {
    return {
      format: {
        type: 'json_schema',
        strict: true,
        schema: RESPONSE_SCHEMA,
      },
    };
  }
  if (RESPONSE_FORMAT === 'json_object') {
    return { format: { type: 'json_object' } };
  }
  return null;
}

function tryParseJson(text) {
  try {
    const parsed = JSON.parse(text);
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch (_) {
    return null;
  }
}

app.post('/ai/merchant-assistant', async (req, res) => {
  try {
    if (!client) {
      res.status(500).json({
        ok: false,
        error: 'OPENAI_API_KEY is not configured on the server.',
      });
      return;
    }

    const payload = req.body || {};
    const question = typeof payload.question === 'string' ? payload.question : '';

    if (question.trim().length < 3) {
      res.status(400).json({ ok: false, error: 'Question is required.' });
      return;
    }

    const language = resolveLanguage({
      language: payload.language,
      locale: payload.locale,
      acceptLanguage: req.headers['accept-language'],
    });
    const languageLabel = LANGUAGE_LABELS[language] || LANGUAGE_LABELS.fr;

    const salesSummary = await loadMerchantSalesSummary({
      resellerId: payload.resellerId,
      merchantId: payload.merchantId,
    });

    const textFormat = buildTextFormat();
    const jsonMode = textFormat != null;
    const instructions = buildSystemPrompt({
      salesSummary,
      languageLabel,
      jsonMode,
    });

    const response = await client.responses.create({
      model: MODEL,
      input: question,
      instructions,
      ...(textFormat ? { text: textFormat } : {}),
      ...(typeof payload.previousResponseId === 'string' &&
      payload.previousResponseId.trim().isNotEmpty
        ? { previous_response_id: payload.previousResponseId.trim() }
        : {}),
    });

    const rawText = (response.output_text || '').trim();
    const structured = rawText ? tryParseJson(rawText) : null;
    const answer =
      (structured && typeof structured.answer === 'string'
        ? structured.answer
        : rawText) || 'No response from model.';

    res.json({
      ok: true,
      answer,
      responseId: response.id,
      structured,
      data: {
        language,
        salesSummary,
        model: MODEL,
      },
    });
  } catch (error) {
    console.error('AI assistant error:', error);
    res.status(500).json({ ok: false, error: 'AI request failed.' });
  }
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`SezaPay AI assistant listening on :${PORT}`);
});
