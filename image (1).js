// Vercel serverless function for image generation (OpenAI). Key stays in Environment Variables.
export default async function handler(req, res) {
  if (req.method !== "POST") return res.status(405).json({ error: "POST only" });
  const prompt = String(req.body?.prompt || "").slice(0, 600);
  if (!prompt) return res.status(400).json({ error: "empty" });
  try {
    const r = await fetch("https://api.openai.com/v1/images/generations", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${process.env.OPENAI_API_KEY}`,
      },
      body: JSON.stringify({ model: "gpt-image-1", prompt, size: "1024x1024" }),
    });
    const d = await r.json();
    res.json({ image: d.data?.[0]?.b64_json || null });
  } catch (e) {
    res.status(500).json({ error: "failed" });
  }
}
