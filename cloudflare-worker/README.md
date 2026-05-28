# MyInventory Appraisal Worker

Cloudflare Worker that proxies AI appraisal requests from the MyInventory app to
the Claude API. The app never sees your Anthropic API key — it lives here as an
encrypted Worker secret.

Flow: **iOS app → this Worker → Claude (Sonnet 4.6 + web search) → app**.

## One-time setup

```bash
cd cloudflare-worker
npm install
npx wrangler login          # opens browser to authorize your Cloudflare account
```

## Store the API key (do NOT put it in any file)

```bash
npx wrangler secret put ANTHROPIC_API_KEY
# paste your sk-ant-... key when prompted
```

## Deploy

```bash
npx wrangler deploy
```

Wrangler prints the deployed URL, e.g. `https://myinventory-appraisal.<your-subdomain>.workers.dev`.

## Wire the app to it

Copy that URL into `MyInventory/Appraisal/AppraisalConfig.swift`, keeping the
`/appraise` path:

```swift
static let endpointURLString = "https://myinventory-appraisal.<your-subdomain>.workers.dev/appraise"
```

## Request / response contract

POST a JSON item payload; the Worker returns:

```json
{
  "estimatedValue": 420.0,
  "replacementValue": 650.0,
  "currency": "USD",
  "summary": "Markdown appraisal text…"
}
```

## Local testing

```bash
npx wrangler dev
curl -X POST http://localhost:8787/appraise \
  -H 'content-type: application/json' \
  -d '{"name":"Herman Miller Aeron chair","condition":"Good","currencyCode":"USD"}'
```
