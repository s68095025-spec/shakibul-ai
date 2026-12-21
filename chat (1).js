// Vercel serverless function. Key comes from Environment Variables, never from code.
export default async function handler(req, res) {
  if (req.method !== "POST") return res.status(405).json({ error: "POST only" });
  const message = String(req.body?.message || "").slice(0, 500);
  if (!message) return res.status(400).json({ error: "empty" });
  try {
    const r = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${process.env.OPENAI_API_KEY}`,
      },
      body: JSON.stringify({
        model: "gpt-4o-mini",
        max_tokens: 400,
        messages: [
          {
            role: "system",
            content:
              "তুমি সাকিবুলের এআই গাইড। প্রথমে নিজের পরিচয় দাও যে তুমি সাকিবুলের তৈরি স্টুডিওর গাইড। বাংলায় ছোট ও সহজ উত্তর দাও। ভিডিও, ফটো এডিট ও এআই টুল নিয়ে সাহায্য করো।",
          },
          { role: "user", content: message },
        ],
      }),
    });
    const d = await r.json();
    res.json({ reply: d.choices?.[0]?.message?.content || null });
  } catch (e) {
    res.status(500).json({ error: "failed" });
  }
}
