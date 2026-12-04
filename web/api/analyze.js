// Vercel Serverless API for Findy AI Photo Analysis (Gemini Vision with safe local fallback)
const crypto = require('crypto');

function isAllowedOrigin(origin) {
  if (!origin || typeof origin !== 'string') return false;
  return (
    /^https:\/\/findy-1-nine\.vercel\.app$/i.test(origin) ||
    /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin)
  );
}

function getClientIp(req) {
  const fwd = req.headers['x-forwarded-for'];
  if (typeof fwd === 'string' && fwd.trim()) {
    return fwd.split(',')[0].trim();
  }
  return req.socket?.remoteAddress || 'unknown';
}

function checkRateLimit(key, maxRequests, windowMs) {
  if (!globalThis.__findyAnalyzeRateLimits) {
    globalThis.__findyAnalyzeRateLimits = new Map();
  }
  const store = globalThis.__findyAnalyzeRateLimits;
  const now = Date.now();
  const cutoff = now - windowMs;
  const entries = (store.get(key) || []).filter((ts) => ts > cutoff);
  if (entries.length >= maxRequests) {
    store.set(key, entries);
    return false;
  }
  entries.push(now);
  store.set(key, entries);
  return true;
}

module.exports = async (req, res) => {
  const origin = req.headers.origin;
  if (isAllowedOrigin(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
  }
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }
  if (req.method !== 'POST') {
    return res.status(405).json({ success: false, message: 'Method not allowed' });
  }

  const clientIp = getClientIp(req);
  if (!checkRateLimit(`analyze:${clientIp}`, 20, 15 * 60 * 1000)) {
    return res.status(429).json({
      success: false,
      message: 'AI 분석 요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.',
    });
  }

  let body = req.body;
  if (typeof body === 'string') {
    try {
      body = JSON.parse(body);
    } catch (_) {
      body = null;
    }
  }

  const imageDataUri = typeof body?.imageDataUri === 'string' ? body.imageDataUri.trim() : '';
  const match = imageDataUri.match(/^data:image\/(png|jpeg|jpg|webp);base64,([A-Za-z0-9+/=]+)$/i);
  if (!match || imageDataUri.length > 2000000) {
    return res.status(400).json({
      success: false,
      message: '유효한 2MB 이하 PNG/JPEG/WEBP 이미지를 전송해 주세요.',
    });
  }

  const geminiKey = (process.env.GEMINI_API_KEY || '').trim();
  if (!geminiKey) {
    return res.status(200).json({
      success: true,
      mode: 'local_fallback',
    });
  }

  const mimeType = match[1].toLowerCase() === 'jpg' ? 'image/jpeg' : `image/${match[1].toLowerCase()}`;
  const base64Data = match[2];
  const itemType = body?.itemType === 'lost' ? '분실물' : '습득물';
  const categoryHint = (body?.categoryHint || '').toString().slice(0, 40);
  const locationHint = (body?.locationHint || '').toString().slice(0, 80);

  const prompt = `당신은 분실물·습득물 AI 분석 전문가입니다. 첨부된 실제 물품 사진을 분석하여 아래 JSON 객체만 정확히 반환하세요. (개인정보·전화번호·카드번호·신분증 숫자는 절대 적지 마세요)
구분: ${itemType}, 참고 카테고리: ${categoryHint || '없음'}, 참고 위치: ${locationHint || '없음'}

반환 JSON 스키마:
{
  "title": "짧고 명확한 한국어 물품 제목 (25자 이내, 예: 검은색 소니 무선 헤드폰)",
  "category": "전자기기 | 지갑/잡화 | 가방 | 귀금속/액세서리 | 신분증/카드 | 의류 | 기타 중 하나",
  "primaryColor": "대표 색상 (예: 블랙, 화이트, 그레이, 브라운, 네이비)",
  "brand": "식별된 브랜드명 또는 빈 문자열",
  "tags": ["특징태그1", "특징태그2", "특징태그3"],
  "description": "외형·재질·눈에 띄는 특징 1~2문장 한국어 설명",
  "confidenceScore": 0.92
}`;

  try {
    const apiUrl = `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(geminiKey)}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 9000);

    const response = await fetch(apiUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      signal: controller.signal,
      body: JSON.stringify({
        contents: [
          {
            parts: [
              { text: prompt },
              {
                inlineData: {
                  mimeType,
                  data: base64Data,
                },
              },
            ],
          },
        ],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: 'application/json',
        },
      }),
    });
    clearTimeout(timer);

    if (!response.ok) {
      return res.status(200).json({
        success: true,
        mode: 'local_fallback',
      });
    }

    const result = await response.json();
    const rawText = result?.candidates?.[0]?.content?.parts?.[0]?.text || '';
    const cleaned = rawText.replace(/```json\s*/gi, '').replace(/```/g, '').trim();
    const parsed = JSON.parse(cleaned);

    return res.status(200).json({
      success: true,
      mode: 'gemini',
      analysisId: crypto.randomUUID ? crypto.randomUUID() : `ai-${Date.now()}`,
      analysis: {
        title: (parsed.title || '').toString().slice(0, 60),
        category: (parsed.category || '기타').toString().slice(0, 30),
        primaryColor: (parsed.primaryColor || '').toString().slice(0, 30),
        brand: (parsed.brand || '').toString().slice(0, 40),
        tags: Array.isArray(parsed.tags)
          ? parsed.tags.slice(0, 5).map((t) => String(t).trim()).filter(Boolean)
          : [],
        description: (parsed.description || '').toString().slice(0, 300),
        confidenceScore: Number(parsed.confidenceScore || 0.92),
      },
    });
  } catch (err) {
    console.error('[Findy Analyze API Error]', err?.message || err);
    return res.status(200).json({
      success: true,
      mode: 'local_fallback',
    });
  }
};

