// Vercel serverless endpoint: keeps the Metered API key off the browser.
const SUPABASE_URL = 'https://goramafpkbqmmfgjakyj.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_G1loHW5DHCp1I1rUqF4wCQ_OXbsGdwe';

module.exports = async function handler(req, res) {
  res.setHeader('Cache-Control', 'no-store, max-age=0');
  if (req.method !== 'GET') {
    res.setHeader('Allow', 'GET');
    return res.status(405).json({ error: 'Method not allowed' });
  }
  const token = (req.headers.authorization || '').replace(/^Bearer\s+/i, '');
  if (!token) return res.status(401).json({ error: 'يجب تسجيل الدخول أولاً' });

  if (process.env.METERED_TURN_ENABLED !== 'true') {
    return res.status(503).json({ error: 'TURN is disabled; using direct STUN connection only' });
  }

  const appName = process.env.METERED_APP_NAME;
  const apiKey = process.env.METERED_TURN_API_KEY;
  if (!appName || !apiKey) {
    return res.status(503).json({ error: 'إعداد Metered لم يكتمل في Vercel بعد' });
  }
  try {
    const authCheck = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: { apikey: SUPABASE_ANON_KEY, Authorization: `Bearer ${token}` }
    });
    if (!authCheck.ok) return res.status(401).json({ error: 'جلسة الدخول غير صالحة' });

    const safeAppName = appName.trim().toLowerCase();
    if (!/^[a-z0-9-]+$/.test(safeAppName)) {
      return res.status(500).json({ error: 'اسم تطبيق Metered غير صالح' });
    }
    const url = `https://${safeAppName}.metered.live/api/v1/turn/credentials?apiKey=${encodeURIComponent(apiKey)}`;
    const turnResponse = await fetch(url, { headers: { Accept: 'application/json' } });
    const iceServers = await turnResponse.json();
    if (!turnResponse.ok || !Array.isArray(iceServers) || !iceServers.length) {
      console.error('Metered TURN credentials request failed:', turnResponse.status);
      return res.status(502).json({ error: 'خدمة TURN لم تُرجع بيانات اتصال صالحة' });
    }
    return res.status(200).json({ iceServers });
  } catch (error) {
    console.error('TURN credentials error:', error);
    return res.status(502).json({ error: 'تعذر الاتصال بخدمة TURN حالياً' });
  }
};
