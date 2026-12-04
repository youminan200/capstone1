// Vercel Serverless API for Korea National Police Agency LOST112 Open API Proxy
function isAllowedOrigin(origin) {
  if (!origin || typeof origin !== 'string') return false;
  return (
    /^https:\/\/findy-1-nine\.vercel\.app$/i.test(origin) ||
    /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin)
  );
}

const SAMPLE_LOST112_ITEMS = [
  {
    id: 'lost112-sample-1',
    badge: '경찰청 LOST112',
    code: 'V2026-042181',
    title: '블랙 몽블랑 가죽 반지갑 (신분증·카드 포함)',
    category: '지갑/잡화',
    custody: '대전둔산경찰서 민원실 유실물계',
    locationName: '대전 서구 둔산동 둔산경찰서 관할',
    latitude: 36.3529,
    longitude: 127.3861,
    match: 'AI 일치율 94%',
    imageUrl: 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'lost112-sample-2',
    badge: '지하철 유실물센터',
    code: 'SUB-112-904',
    title: '삼성 갤럭시 버즈2 프로 (화이트 · 키링 부착)',
    category: '전자기기',
    custody: '대전교통공사 시청역 고객안내센터',
    locationName: '대전 서구 둔산동 시청역 역무실',
    latitude: 36.3514,
    longitude: 127.3879,
    match: 'AI 일치율 91%',
    imageUrl: 'https://images.unsplash.com/photo-1590658268037-6bf12165a8df?auto=format&fit=crop&w=600&q=80',
  },
  {
    id: 'lost112-sample-3',
    badge: '경찰청 LOST112',
    code: 'V2026-041990',
    title: '애플 에어팟 맥스 (실버 헤드폰)',
    category: '전자기기',
    custody: '서울강남경찰서 생활질서계 유실물창고',
    locationName: '서울 강남구 역삼동 강남역 인근',
    latitude: 37.4981,
    longitude: 127.0276,
    match: 'AI 일치율 88%',
    imageUrl: 'https://images.unsplash.com/photo-1613040809024-b4ef7ba99bc3?auto=format&fit=crop&w=600&q=80',
  },
];

function extractXmlTag(block, tag) {
  const re = new RegExp(`<${tag}>([\\s\\S]*?)<\\/${tag}>`, 'i');
  const m = block.match(re);
  if (!m) return '';
  return m[1]
    .replace(/<!\[CDATA\[([\s\S]*?)\]\]>/g, '$1')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .trim();
}

function parseLost112Xml(xmlText) {
  const items = [];
  const itemMatches = xmlText.match(/<item>[\s\S]*?<\/item>/gi) || [];
  for (let i = 0; i < Math.min(itemMatches.length, 10); i++) {
    const block = itemMatches[i];
    const atcId = extractXmlTag(block, 'atcId') || `lost112-${Date.now()}-${i}`;
    const fdPrdtNm = extractXmlTag(block, 'fdPrdtNm') || extractXmlTag(block, 'fdSbjt') || '경찰청 등록 습득물';
    const depPlace = extractXmlTag(block, 'depPlace') || '관할 경찰서 유실물계';
    const prdtClNm = extractXmlTag(block, 'prdtClNm') || '기타';
    const fdFilePathImg = extractXmlTag(block, 'fdFilePathImg');
    const safeImg =
      /^https?:\/\//i.test(fdFilePathImg) && !fdFilePathImg.includes('no_img')
        ? fdFilePathImg
        : 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?auto=format&fit=crop&w=600&q=80';

    let category = '기타';
    if (prdtClNm.includes('지갑')) category = '지갑/잡화';
    else if (prdtClNm.includes('가방')) category = '가방';
    else if (prdtClNm.includes('전자') || prdtClNm.includes('휴대폰') || prdtClNm.includes('컴퓨터')) category = '전자기기';
    else if (prdtClNm.includes('카드') || prdtClNm.includes('신분증')) category = '신분증/카드';

    items.push({
      id: `lost112-${atcId}`,
      badge: '경찰청 LOST112 실시간',
      code: atcId,
      title: fdPrdtNm,
      category,
      custody: depPlace,
      locationName: depPlace,
      latitude: 36.3529 + (i * 0.0012),
      longitude: 127.3861 + (i * 0.0012),
      match: 'LOST112 실시간 수신',
      imageUrl: safeImg,
    });
  }
  return items;
}

module.exports = async (req, res) => {
  const origin = req.headers.origin;
  if (isAllowedOrigin(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin);
  }
  res.setHeader('Vary', 'Origin');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }
  if (req.method !== 'GET') {
    return res.status(405).json({ success: false, message: 'Method not allowed' });
  }

  const serviceKey = (process.env.DATA_GO_KR_API_KEY || '').trim();
  if (!serviceKey) {
    return res.status(200).json({
      success: true,
      source: 'sample_fallback',
      items: SAMPLE_LOST112_ITEMS,
    });
  }

  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 7000);
    const url =
      `http://apis.data.go.kr/1320000/LosfundInfoInqireService/getLosfundInfoAccToClAreaPd` +
      `?serviceKey=${encodeURIComponent(serviceKey)}&numOfRows=8&pageNo=1`;

    const response = await fetch(url, { signal: controller.signal });
    clearTimeout(timer);

    if (!response.ok) {
      return res.status(200).json({
        success: true,
        source: 'sample_fallback',
        items: SAMPLE_LOST112_ITEMS,
      });
    }

    const xml = await response.text();
    const parsed = parseLost112Xml(xml);
    if (parsed.length === 0) {
      return res.status(200).json({
        success: true,
        source: 'sample_fallback',
        items: SAMPLE_LOST112_ITEMS,
      });
    }

    return res.status(200).json({
      success: true,
      source: 'lost112_live',
      items: parsed,
    });
  } catch (err) {
    console.error('[Findy LOST112 API Error]', err?.message || err);
    return res.status(200).json({
      success: true,
      source: 'sample_fallback',
      items: SAMPLE_LOST112_ITEMS,
    });
  }
};

