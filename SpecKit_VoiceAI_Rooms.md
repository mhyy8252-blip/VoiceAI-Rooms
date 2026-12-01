# SpecKit — VoiceAI Rooms (نماذج AI بديلة)

Nov 23, 2026

---

## نظرة عامة على التعديل

المشروع محدد حالياً بـ `claude-sonnet-4-6` كنموذج AI وحيد. الهدف من هذه الـ SpecKit هو استبدال هذا النموذج — أو جعله اختيارياً — بنماذج أرخص تكلفةً لخفض تكاليف التشغيل دون التأثير الجوهري على تجربة المستخدم.

**أسباب الاستبدال:**

- تكلفة `claude-sonnet-4-6` مرتفعة نسبياً لتطبيق يستخدم AI بكثافة (محادثة، تلخيص، ترجمة، تحليل مشاعر)
- معظم حالات الاستخدام في VoiceAI Rooms لا تتطلب قدرات النموذج المتقدمة — الردود قصيرة والمهام بسيطة
- التوفير المحتمل يصل إلى **70–90%** من تكلفة AI عند اختيار النموذج المناسب
- المشروع frontend-only بدون backend، مما يعني أن مفتاح API مكشوف — كلما كانت التكلفة لكل طلب أقل، كلما قل الضرر عند الاستخدام الزائد

---

## مقارنة النماذج البديلة الرخيصة

الأسعار لكل مليون Token (input / output) — نوفمبر 2026، والأرقام تقريبية وقابلة للتغيير.

| النموذج | المزود | Input ($/M) | Output ($/M) | سرعة الرد | دعم العربية | الحد الأقصى للـ Context | ملاحظات |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **claude-haiku-5-5** | Anthropic | ~$0.80 | ~$4.00 | ممتاز | ممتاز | 200K | الأرخص من Anthropic، API مألوف |
| **gemini-2.0-flash** | Google | ~$0.10 | ~$0.40 | ممتاز | جيد جداً | 1M | الأرخص إجمالاً، واجهة مشابهة |
| **gemini-2.5-flash** | Google | ~$0.30 | ~$2.50 | جيد | جيد جداً | 1M | توازن بين التكلفة والجودة |
| **gpt-4o-mini** | OpenAI | ~$0.15 | ~$0.60 | ممتاز | جيد | 128K | شائع، وثائق وفيرة |
| **llama-3.3-70b** | Groq/Together | ~$0.59 | ~$0.79 | سريع جداً | متوسط | 128K | مفتوح المصدر، latency منخفض |
| **mistral-small** | Mistral AI | ~$0.20 | ~$0.60 | جيد | متوسط | 128K | قوي في المهام التقنية |
| **claude-sonnet-4-6** *(الحالي)* | Anthropic | ~$3.00 | ~$15.00 | جيد | ممتاز | 200K | مرجع للمقارنة |

**خلاصة التوفير:** الانتقال من `claude-sonnet-4-6` إلى `gemini-2.0-flash` يوفر ~96% من تكلفة الـ Output — أكبر بند في الفاتورة.

---

## النموذج المُوصى به لكل حالة استخدام

كل ميزة AI في المشروع لها متطلبات مختلفة — الجدول يحدد النموذج الأمثل لكل منها.

| حالة الاستخدام | الميزة في المشروع | النموذج المُوصى | البديل | السبب |
| --- | --- | --- | --- | --- |
| **المحادثة التفاعلية** | الدردشة مع AI في الغرفة | `gemini-2.0-flash` | `claude-haiku-5-5` | ردود قصيرة + تكلفة منخفضة |
| **تلخيص المحادثات** | تلخيص الجلسة الصوتية | `gemini-2.5-flash` | `gpt-4o-mini` | يحتاج Context طويل |
| **الترجمة الفورية** | ترجمة بين المستخدمين | `gemini-2.0-flash` | `gpt-4o-mini` | سرعة + دقة كافية |
| **تحليل المشاعر** | قياس نبرة المحادثة | `gemini-2.0-flash` | `mistral-small` | مهمة تصنيف بسيطة |
| **الاقتراحات الذكية** | اقتراح ردود أثناء الحديث | `gemini-2.0-flash` | `gpt-4o-mini` | latency منخفض ضروري |
| **تحديد المتحدث** | Speaker Diarization | Web Speech API فقط | لا يحتاج AI | لا حاجة لـ LLM هنا |
| **توليد الردود الصوتية** | TTS من رد AI | Web Speech Synthesis | لا يحتاج AI | المتصفح يتولى الأمر |

**التوصية الموحدة للمشروع:** استخدام `gemini-2.0-flash` كنموذج أساسي افتراضي لجميع حالات الاستخدام، مع إمكانية التبديل من Admin Panel إلى أي نموذج آخر.

---

## التعديلات المطلوبة على `ai.js`

### 1. إعادة هيكلة نقطة التكامل (AI Provider Abstraction)

بدلاً من استدعاء Anthropic مباشرة، نُنشئ طبقة وسيطة تدعم أي مزود:

```javascript
// ai.js — Provider Abstraction Layer

const AI_PROVIDERS = {
  anthropic: {
    name: 'Anthropic',
    endpoint: 'https://api.anthropic.com/v1/messages',
    models: ['claude-haiku-5-5', 'claude-sonnet-4-6'],
    defaultModel: 'claude-haiku-5-5',
    buildHeaders: (apiKey) => ({
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
      'anthropic-version': '2023-06-01',
      'anthropic-dangerous-direct-browser-access': 'true'
    }),
    buildBody: (model, messages, systemPrompt, maxTokens, temperature) => ({
      model,
      max_tokens: maxTokens,
      temperature,
      system: systemPrompt,
      messages
    }),
    parseResponse: (data) => data.content?.[0]?.text || ''
  },

  google: {
    name: 'Google Gemini',
    endpoint: (model, apiKey) =>
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${apiKey}`,
    models: ['gemini-2.0-flash', 'gemini-2.5-flash'],
    defaultModel: 'gemini-2.0-flash',
    buildHeaders: () => ({ 'Content-Type': 'application/json' }),
    buildBody: (model, messages, systemPrompt, maxTokens, temperature) => ({
      system_instruction: { parts: [{ text: systemPrompt }] },
      contents: messages.map(m => ({
        role: m.role === 'assistant' ? 'model' : 'user',
        parts: [{ text: m.content }]
      })),
      generationConfig: { maxOutputTokens: maxTokens, temperature }
    }),
    parseResponse: (data) => data.candidates?.[0]?.content?.parts?.[0]?.text || ''
  },

  openai: {
    name: 'OpenAI',
    endpoint: 'https://api.openai.com/v1/chat/completions',
    models: ['gpt-4o-mini'],
    defaultModel: 'gpt-4o-mini',
    buildHeaders: (apiKey) => ({
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${apiKey}`
    }),
    buildBody: (model, messages, systemPrompt, maxTokens, temperature) => ({
      model,
      max_tokens: maxTokens,
      temperature,
      messages: [{ role: 'system', content: systemPrompt }, ...messages]
    }),
    parseResponse: (data) => data.choices?.[0]?.message?.content || ''
  }
};

// الدالة الموحدة لإرسال طلب AI
async function sendAIRequest(userMessage, conversationHistory = []) {
  const settings = AppState.get('aiSettings');
  const provider = AI_PROVIDERS[settings.provider];
  if (!provider) throw new Error('مزود AI غير معروف');

  const messages = [
    ...conversationHistory,
    { role: 'user', content: userMessage }
  ];

  const endpoint = typeof provider.endpoint === 'function'
    ? provider.endpoint(settings.model, settings.apiKey)
    : provider.endpoint;

  const response = await fetch(endpoint, {
    method: 'POST',
    headers: provider.buildHeaders(settings.apiKey),
    body: JSON.stringify(provider.buildBody(
      settings.model,
      messages,
      settings.systemPrompt,
      settings.maxTokens,
      settings.temperature
    ))
  });

  if (!response.ok) {
    const err = await response.json().catch(() => ({}));
    throw new Error(err.error?.message || `فشل الطلب: ${response.status}`);
  }

  const data = await response.json();
  return provider.parseResponse(data);
}
```

### 2. إعدادات AI الافتراضية (تُخزَّن في localStorage)

```javascript
const DEFAULT_AI_SETTINGS = {
  provider: 'google',           // المزود الافتراضي
  model: 'gemini-2.0-flash',    // النموذج الافتراضي
  apiKey: '',                   // يُدخله المستخدم من Admin Panel
  maxTokens: 1000,
  temperature: 0.7,
  systemPrompt: 'أنت مساعد ذكي ومفيد في غرف الدردشة الصوتية. كن مختصراً وودوداً.'
};
```

---

## تعديل Admin Panel — قسم إعدادات الذكاء الاصطناعي

القسم 5.5 في المتطلبات الأصلية يذكر `claude-sonnet-4-6` كنموذج ثابت. يجب توسيعه ليدعم التبديل بين المزودين.

### واجهة المستخدم المطلوبة

```
┌─────────────────────────────────────────────────────┐
│  🤖 إعدادات الذكاء الاصطناعي                        │
│  ─────────────────────────────────────────────────  │
│                                                     │
│  مزود AI:  [ Anthropic ▼ | Google ▼ | OpenAI ▼ ]   │
│                                                     │
│  النموذج:  [ gemini-2.0-flash ▼ ]                  │
│            (تتغير الخيارات حسب المزود)              │
│                                                     │
│  مفتاح API: [••••••••••••••••••] [إظهار] [اختبار]  │
│                                                     │
│  حد الرموز (Max Tokens): [ 1000 ]                   │
│  درجة الإبداع (Temp):   [ 0.7  ] ━━●━━━ 0 ← → 1   │
│                                                     │
│  System Prompt:                                     │
│  ┌─────────────────────────────────────────────┐   │
│  │ أنت مساعد ودود في غرف الدردشة...           │   │
│  └─────────────────────────────────────────────┘   │
│                                                     │
│  إحصائيات الاستخدام:                               │
│  طلبات اليوم: 142 | تكلفة تقديرية: $0.023          │
│  [عرض تقرير مفصّل]                                 │
│                                                     │
│  [ حفظ الإعدادات ]  [ إعادة تعيين ]                │
└─────────────────────────────────────────────────────┘
```

### الكود المطلوب في `admin.js`

```javascript
// قاموس النماذج المتاحة لكل مزود
const PROVIDER_MODELS = {
  anthropic: ['claude-haiku-5-5', 'claude-sonnet-4-6'],
  google:    ['gemini-2.0-flash', 'gemini-2.5-flash'],
  openai:    ['gpt-4o-mini']
};

// عند تغيير المزود، تُحدَّث قائمة النماذج تلقائياً
document.getElementById('ai-provider').addEventListener('change', (e) => {
  const provider = e.target.value;
  const modelSelect = document.getElementById('ai-model');
  modelSelect.innerHTML = PROVIDER_MODELS[provider]
    .map(m => `<option value="${m}">${m}</option>`).join('');
  modelSelect.value = AI_PROVIDERS[provider].defaultModel;
});

// حساب التكلفة التقديرية (تقريبي)
const COST_PER_1M = {
  'claude-haiku-5-5':  { in: 0.80,  out: 4.00  },
  'claude-sonnet-4-6': { in: 3.00,  out: 15.00 },
  'gemini-2.0-flash':  { in: 0.10,  out: 0.40  },
  'gemini-2.5-flash':  { in: 0.30,  out: 2.50  },
  'gpt-4o-mini':       { in: 0.15,  out: 0.60  }
};

function estimateDailyCost(requests, avgInputTokens, avgOutputTokens, model) {
  const cost = COST_PER_1M[model];
  if (!cost) return 0;
  return (
    (requests * avgInputTokens  / 1_000_000) * cost.in  +
    (requests * avgOutputTokens / 1_000_000) * cost.out
  ).toFixed(4);
}
```

---

## استراتيجية تقليل التكلفة (Prompt Optimization)

اختيار النموذج الأرخص هو الخطوة الأولى فقط — هذه ممارسات إضافية تخفض الفاتورة بشكل كبير.

### 1. تقليل حجم System Prompt

```javascript
// ❌ System Prompt مطوّل (250 token)
const LONG_PROMPT = `أنت مساعد ذكاء اصطناعي متطور...
[فقرات طويلة عن الشخصية والقواعد والسياق...]`;

// ✅ System Prompt مضغوط (40 token)
const SHORT_PROMPT = `مساعد ودود في غرف صوتية. ردود قصيرة، عربي/إنجليزي.`;
// التوفير: ~210 token × $0.40/M = $0.000084 لكل طلب
// على 10,000 طلب/يوم = ~$0.84/يوم توفير إضافي
```

### 2. تحديد Max Tokens حسب نوع المهمة

```javascript
const TASK_MAX_TOKENS = {
  chat_reply:        150,   // رد في دردشة — قصير دائماً
  sentiment_analysis: 50,   // تصنيف فقط: إيجابي/سلبي/محايد
  translation:       300,   // يعتمد على طول النص
  summary:           500,   // ملخص الجلسة
  suggestion:        100    // اقتراح رد
};

async function sendAIRequest(message, taskType = 'chat_reply') {
  const maxTokens = TASK_MAX_TOKENS[taskType] || 500;
  // ...
}
```

### 3. Caching للردود المتكررة

```javascript
const responseCache = new Map();

async function cachedAIRequest(message, taskType) {
  const cacheKey = `${taskType}:${message.trim().toLowerCase().slice(0, 100)}`;
  if (responseCache.has(cacheKey)) {
    return responseCache.get(cacheKey); // مجاني!
  }
  const response = await sendAIRequest(message, taskType);
  responseCache.set(cacheKey, response);
  setTimeout(() => responseCache.delete(cacheKey), 5 * 60 * 1000);
  return response;
}
```

### 4. Rate Limiting لكل مستخدم

```javascript
const userRequestCounts = new Map();

function checkRateLimit(userId) {
  const now = Date.now();
  const userLog = userRequestCounts.get(userId) || [];
  const recent = userLog.filter(t => now - t < 60_000);
  if (recent.length >= 20) throw new Error('تجاوزت حد الطلبات — انتظر دقيقة');
  recent.push(now);
  userRequestCounts.set(userId, recent);
}
```

---

## Fallback Strategy — خطة الاحتياط عند فشل النموذج

### آلية التدرج التلقائي (Auto-fallback)

```javascript
const FALLBACK_CHAIN = [
  { provider: 'google',    model: 'gemini-2.0-flash' },  // الأول
  { provider: 'openai',   model: 'gpt-4o-mini'       },  // إذا فشل Google
  { provider: 'anthropic', model: 'claude-haiku-5-5' }   // آخر خيار
];

async function sendWithFallback(message, taskType) {
  for (const { provider, model } of FALLBACK_CHAIN) {
    try {
      const tempSettings = { ...AppState.get('aiSettings'), provider, model };
      return await sendAIRequest(message, taskType, tempSettings);
    } catch (err) {
      console.warn(`فشل ${provider}/${model}:`, err.message);
    }
  }
  throw new Error('AI غير متاح حالياً — حاول لاحقاً');
}
```

### رموز الخطأ وكيفية التعامل معها

| رمز الخطأ | السبب | الحل |
| --- | --- | --- |
| `429 Too Many Requests` | تجاوز حد API | انتظر وأعد المحاولة بعد X ثانية |
| `401 Unauthorized` | مفتاح API خاطئ | أبلغ المستخدم لتحديث المفتاح في Admin |
| `400 Bad Request` | طلب مشوّه | سجّل الخطأ، لا تعيد المحاولة |
| `503 Service Unavailable` | المزود معطّل | انتقل للـ Fallback التالي |
| `timeout` | الشبكة بطيئة | Retry بعد 3 ثوانٍ، مرة واحدة فقط |

### إشعار المستخدم عند التدرج

```javascript
function notifyFallback(fromModel, toModel) {
  if (AppState.get('aiSettings').showFallbackNotice) {
    showToast(`تم التبديل من ${fromModel} إلى ${toModel} مؤقتاً`, 'info', 3000);
  }
}
```

---

## التعديلات على هيكل البيانات

### تعديل كائن الغرفة (Room Object)

الحقل `aiPersonality` الحالي يصف الشخصية فقط. يُستبدل بـ `aiConfig` أوسع:

```json
// قبل
{
  "aiEnabled": true,
  "aiPersonality": "helpful assistant"
}

// بعد
{
  "aiEnabled": true,
  "aiConfig": {
    "provider": "google",
    "model": "gemini-2.0-flash",
    "systemPrompt": "مساعد متخصص في مناقشات التقنية.",
    "maxTokens": 500,
    "temperature": 0.7,
    "taskConfig": {
      "chat_reply":   { "model": "gemini-2.0-flash", "maxTokens": 150 },
      "summary":      { "model": "gemini-2.5-flash", "maxTokens": 500 },
      "translation":  { "model": "gemini-2.0-flash", "maxTokens": 300 },
      "sentiment":    { "model": "gemini-2.0-flash", "maxTokens": 50  }
    }
  }
}
```

### تعديل إعدادات المستخدم (User Settings)

```json
{
  "settings": {
    "theme": "nebula",
    "language": "ar",
    "notifications": true,
    "aiEnabled": true,
    "aiProvider": "google",
    "aiModel": "gemini-2.0-flash"
  }
}
```

### مفتاح localStorage المُعدَّل

```javascript
// قبل
localStorage.setItem('anthropicApiKey', key);

// بعد
localStorage.setItem('aiSettings', JSON.stringify({
  provider: 'google',
  model: 'gemini-2.0-flash',
  keys: {
    anthropic: '',
    google:    '',
    openai:    ''
  },
  systemPrompt: '...',
  maxTokens: 1000,
  temperature: 0.7
}));
```

---

## خطة التنفيذ والمراحل المعدّلة

المراحل الأصلية تبقى كما هي، مع إضافة مهام محددة في المرحلة 3.

### مهام إضافية في المرحلة 3 (الذكاء الاصطناعي)

| المهمة | الملف | الوقت التقديري | الأولوية |
| --- | --- | --- | --- |
| بناء `AI_PROVIDERS` object | `ai.js` | 2 ساعة | 🔴 ضرورية |
| دالة `sendAIRequest` الموحدة | `ai.js` | 1 ساعة | 🔴 ضرورية |
| تعديل Admin Panel للمزودين | `admin.js` | 3 ساعات | 🔴 ضرورية |
| حساب التكلفة التقديرية | `admin.js` | 1 ساعة | 🟡 مهمة |
| Response Cache | `ai.js` | 1 ساعة | 🟡 مهمة |
| Rate Limiting | `ai.js` | 1 ساعة | 🟡 مهمة |
| Fallback Chain | `ai.js` | 2 ساعات | 🟡 مهمة |
| تقليل System Prompt | `state.js` | 30 دقيقة | 🟢 اختيارية |
| Task-specific max tokens | `ai.js` | 30 دقيقة | 🟢 اختيارية |

**مجموع الوقت الإضافي:** ~12 ساعة عمل فوق المرحلة 3 الأصلية.

### ترتيب التنفيذ المقترح داخل المرحلة 3

1. ابدأ بـ `AI_PROVIDERS` object ودالة `sendAIRequest` — أساس كل شيء
2. اختبر مع `gemini-2.0-flash` بمفتاح تجريبي
3. عدّل Admin Panel ليدعم التبديل بين المزودين
4. أضف Cache وRate Limiting
5. أضف Fallback Chain آخراً بعد التأكد من عمل كل مزود

---

## مخاطر وتوصيات نهائية

### المخاطر المحتملة عند استخدام نماذج بديلة

| المخاطرة | الاحتمالية | الأثر | الحل |
| --- | --- | --- | --- |
| جودة ردود أقل بالعربية | متوسطة | متوسط | اختبر الجودة، اضبط System Prompt |
| تغيير سياسات المزود أو الأسعار | منخفضة | عالٍ | راقب الإعلانات، الـ Fallback يحمي |
| مفاتيح API مكشوفة في frontend | عالية | عالٍ | اقرأ ملاحظة الأمان أدناه |
| اختلاف سلوك النموذج بين المزودين | متوسطة | منخفض | اختبر كل ميزة مع كل مزود |
| حدود Rate Limit مختلفة | متوسطة | متوسط | راجع توثيق كل مزود |

### ⚠ ملاحظة أمان مهمة

مفاتيح API في `localStorage` **مكشوفة لأي مستخدم** يفتح Developer Tools. هذا مقبول في مرحلة التطوير، لكن في الإنتاج:

- الحل المثالي: إضافة backend خفيف (Node.js / Cloudflare Worker) يستقبل الطلبات ويمرّرها للـ API بدون كشف المفتاح
- الحل المؤقت: استخدام نماذج رخيصة جداً لتقليل الضرر عند الاستخدام الزائد، وإضافة Rate Limiting صارم
- إضافة CORS headers مناسبة إذا استخدمت Cloudflare Worker

### التوصية النهائية الموجزة

1. **المزود الافتراضي:** Google Gemini (`gemini-2.0-flash`) — أرخص خيار بجودة جيدة
2. **الاحتياط الأول:** OpenAI (`gpt-4o-mini`) — واسع الانتشار وموثوق
3. **الاحتياط الأخير:** Anthropic (`claude-haiku-5-5`) — الأقرب للنموذج الأصلي إذا احتجت تشابهاً في السلوك
4. **اجعل التبديل سهلاً** من Admin Panel — هذا أهم قرار معماري في هذا التعديل
5. **قس التكلفة فعلياً** بعد أسبوع من الاستخدام الحقيقي وعدّل النموذج بناءً على البيانات
