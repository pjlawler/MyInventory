export interface Env {
  ANTHROPIC_API_KEY: string;
}

interface ItemPayload {
  name?: string;
  description?: string;
  category?: string;
  location?: string;
  condition?: string;
  quantity?: number;
  modelNumber?: string;
  serialNumber?: string;
  vendor?: string;
  purchasePrice?: number;
  purchaseDate?: string;
  currencyCode?: string;
  notes?: string;
}

interface Appraisal {
  estimatedValue: number;
  replacementValue: number;
  currency: string;
  summary: string;
}

const MODEL = "claude-sonnet-4-6";

const SYSTEM_PROMPT = `You are a professional personal-property appraiser preparing a valuation for a home inventory and insurance record. You will receive structured details about a single item.

Before estimating value, use the web_search tool to research current market prices, recent resale/auction listings, and new replacement costs for comparable items. Take the item's condition, age, brand, and model into account.

Respond with ONLY a single JSON object — no surrounding prose, no markdown code fences — with exactly these keys:
- "estimatedValue": number — the item's current fair-market / resale value in the item's currency, as a plain number (no symbols, no commas).
- "replacementValue": number — the cost to replace it with a comparable new or equivalent item, as a plain number.
- "currency": string — the ISO 4217 currency code used (default to the item's provided currency).
- "summary": string — a comprehensive appraisal in markdown covering how you arrived at the values, the comparable sources/prices you found, the effect of condition and age, depreciation, and any caveats or assumptions. Informative but concise.

If you cannot find solid market data, provide your best estimate and say so in the summary.`;

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { headers: corsHeaders() });
    }
    if (request.method !== "POST") {
      return json({ error: "Method not allowed" }, 405);
    }
    if (!env.ANTHROPIC_API_KEY) {
      return json({ error: "Worker is missing the ANTHROPIC_API_KEY secret." }, 500);
    }

    let item: ItemPayload;
    try {
      item = (await request.json()) as ItemPayload;
    } catch {
      return json({ error: "Invalid JSON body." }, 400);
    }

    let anthropicResponse: Response;
    try {
      anthropicResponse = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: {
          "content-type": "application/json",
          "x-api-key": env.ANTHROPIC_API_KEY,
          "anthropic-version": "2023-06-01",
        },
        body: JSON.stringify({
          model: MODEL,
          max_tokens: 3000,
          system: [
            { type: "text", text: SYSTEM_PROMPT, cache_control: { type: "ephemeral" } },
          ],
          tools: [{ type: "web_search_20250305", name: "web_search", max_uses: 5 }],
          messages: [{ role: "user", content: buildPrompt(item) }],
        }),
      });
    } catch (err) {
      return json({ error: `Could not reach Claude API: ${String(err)}` }, 502);
    }

    if (!anthropicResponse.ok) {
      const detail = await anthropicResponse.text();
      return json({ error: `Claude API error (${anthropicResponse.status}): ${detail}` }, 502);
    }

    const data = (await anthropicResponse.json()) as { content?: Array<{ type: string; text?: string }> };
    const text = (data.content ?? [])
      .filter((block) => block.type === "text" && typeof block.text === "string")
      .map((block) => block.text as string)
      .join("\n");

    const appraisal = parseAppraisal(text, item.currencyCode);
    if (!appraisal) {
      return json({ error: "Could not parse an appraisal from the model response." }, 502);
    }

    return json(appraisal, 200);
  },
};

function buildPrompt(item: ItemPayload): string {
  const lines: string[] = ["Appraise the following item:", ""];
  const add = (label: string, value: unknown) => {
    if (value !== undefined && value !== null && `${value}`.trim() !== "") {
      lines.push(`- ${label}: ${value}`);
    }
  };
  add("Name", item.name);
  add("Description", item.description);
  add("Category", item.category);
  add("Location", item.location);
  add("Condition", item.condition);
  add("Quantity", item.quantity);
  add("Model number", item.modelNumber);
  add("Serial number", item.serialNumber);
  add("Vendor / store", item.vendor);
  add("Original purchase price", item.purchasePrice);
  add("Purchase date", item.purchaseDate);
  add("Currency", item.currencyCode);
  add("Notes", item.notes);
  return lines.join("\n");
}

function parseAppraisal(text: string, fallbackCurrency?: string): Appraisal | null {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start === -1 || end === -1 || end <= start) return null;
  try {
    const raw = JSON.parse(text.slice(start, end + 1));
    const estimatedValue = Number(raw.estimatedValue);
    const replacementValue = Number(raw.replacementValue);
    if (!Number.isFinite(estimatedValue) || !Number.isFinite(replacementValue)) return null;
    return {
      estimatedValue,
      replacementValue,
      currency: typeof raw.currency === "string" && raw.currency ? raw.currency : (fallbackCurrency ?? "USD"),
      summary: typeof raw.summary === "string" ? stripCitations(raw.summary) : "",
    };
  } catch {
    return null;
  }
}

function stripCitations(text: string): string {
  return text.replace(/<\/?cite[^>]*>/g, "");
}

function corsHeaders(): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "content-type",
  };
}

function json(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...corsHeaders() },
  });
}
