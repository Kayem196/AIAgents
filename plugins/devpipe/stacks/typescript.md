# Stack pack: Web / TypeScript

## Detect
`package.json`, `tsconfig.json`, `pnpm-lock.yaml` / `package-lock.json` / `bun.lock`, `vite.config.*`, `next.config.*`, `react-router.config.*`, `astro.config.*`.

## Project layout
**Pick the shape before the tools.** Most failures here are a SaaS architecture on a weekend project, or a static-site mindset on something that takes payments.

| Use case | Default shape | What you do *not* need |
|---|---|---|
| Static / docs / marketing site | Astro or a Vite static build on a static host/CDN. A form posts to one serverless function or a hosted form service. | Server, database, auth, workspace, OTel |
| SPA + small API (personal tool, internal app, game companion site) | Vite + React SPA, plus a Hono or Fastify API served on the **same origin** (`/api/*`). The API *is* the BFF: it holds the session and any third-party credentials. | CORS (same origin), SSR, queues, microservices, OpenAPI unless others consume it |
| SEO-sensitive or content-heavy app, one deployable | Next.js (App Router) or React Router v7 framework mode. Server code lives beside UI code, so the Data Access Layer rule below is mandatory. | A separate API service (until a second client appears) |
| Server-to-server API (Roblox game servers, M365 automation, partner integrations) | Hono/Fastify service; no browser involved. | Cookies, CSRF, CSP. Authenticate with per-caller API keys, HMAC or OAuth client credentials instead. |
| Production SaaS (multi-tenant, payments, SLAs) | One of the above + Postgres + a worker process for background jobs + structured logs/tracing + preview environments. Tenant ID enforced in the data layer. | Microservices, Kubernetes, GraphQL, event sourcing; each needs an ADR with a concrete driver |

Single app (Vite SPA + API in one package, or an SSR framework):
```
src/  (server/ and client/ split if both exist; server-only modules never imported by client code)
tests/                 or colocated *.test.ts
package.json  tsconfig.json  .env.example  pnpm-workspace.yaml (pnpm settings live here even for one package)
```
Use a **pnpm workspace** only when there are two or more deployables (e.g. `apps/web`, `apps/api`, `apps/worker`) sharing code via `packages/shared` (schemas, types; no server-only imports).

## Tooling
Baseline as of 2026-10 (the architect re-checks versions and records them in an ADR):
- **Node.js**: 24 is Active LTS; **26 becomes LTS on 2026-10-28**, so new projects target 26. Until Node 27, never deploy odd-numbered (non-LTS) lines. Node 22 is EOL 2027-04-30; plan the upgrade. From Node 27 (2027) there is one major per year and every release becomes LTS. Pin with `engines` + `.nvmrc`/`.node-version`.
- **TypeScript**: TS 7.0 (native Go compiler, ~10x faster `tsc`) is now the `typescript` package, but it has **no programmatic API until 7.1**. typescript-eslint typed linting and Volar-based tooling (Vue, Astro, Svelte, Angular, MDX) still need TS 6. Default: if you use either, keep `typescript` resolved to 6.x (the TS team documents an npm-alias recipe for running 7 alongside); otherwise use 7. Re-check when 7.1 ships.
- **tsconfig**: `strict` is now the default but set it explicitly. Add `noUncheckedIndexedAccess`, `verbatimModuleSyntax`, `isolatedModules`, `skipLibCheck`, and an explicit `types: ["node"]` (TS 6+ no longer auto-includes `@types/*`). For bundled front ends: `module: "preserve"`, `moduleResolution: "bundler"`, `noEmit`. For Node code: `module: "nodenext"`. `baseUrl`, `moduleResolution: node10`, `target: es5` and `outFile` are removed in TS 7.
- **Running TS on Node**: Node strips types natively (stable in 24/26), so back ends, scripts and CLIs run with `node src/main.ts`. No ts-node and no build step needed for an app you deploy yourself. Requirements: `erasableSyntaxOnly` (no `enum`, parameter properties, or runtime `namespace`; use `as const` objects), explicit `.ts` import extensions with `rewriteRelativeImportExtensions`, no `paths` aliases (Node ignores tsconfig; use package.json `imports` `#aliases`). Node does **not** type-check: CI runs `tsc --noEmit`. Libraries you publish still emit JS + `.d.ts` (Node refuses TS inside `node_modules`). Use `tsx` only if you need decorators or `paths`.
- **Package manager: pnpm 12** (a Rust rewrite, stable since 2026-08-26; all pnpm 11 settings carry over, and 11 is in maintenance). Its defaults are the supply-chain controls you want (see Security), so don't loosen them. Corepack is not bundled from Node 25 on: install pnpm in CI via its setup action and pin it with `packageManager` in package.json. npm 12 is acceptable for single-package projects (it now blocks dependency install scripts by default). Use Bun only via an ADR, after confirming the deploy target and every native dependency support it.
- **Front end**: Vite 8 + React 19. Next.js 16 or React Router v7 framework mode when SSR or SEO matters (see the table). Astro for content sites.
- **Back end**: **Hono** (small, Web-standard `Request`/`Response`, runs on Node, Bun, Workers and Lambda) or **Fastify 5** (mature plugin ecosystem, schema-based validation). Express 5 only to fit an existing codebase.
- **Validation**: **Zod 4** at every trust boundary; infer TS types from schemas. Prefer **Valibot** (or `zod/mini`) only for schemas shipped to the browser when bundle size matters. Both implement Standard Schema, so frameworks accept either.
- **Data**: Postgres for anything multi-user; SQLite for single-user tools. **Drizzle** (SQL-shaped; stable line is 0.45, 1.0 is still RC, so pin and read the changelog), **Prisma 7** (Rust-free TS client with a small WASM query compiler; every database needs a driver adapter; best migrations DX; Prisma 8 is in RC) or **Kysely** (typed query builder only). The ORM choice needs an ADR.
- **Auth**: managed IdP (Entra ID / External ID, Auth0, Clerk, Cognito, Supabase Auth) when you need SSO, MFA or enterprise customers. Use **Better Auth** for self-hosted sessions. For Entra, use MSAL Node as a *confidential* client in the server. Auth.js is in security-fixes-only maintenance (its maintainers recommend Better Auth for new projects). **Lucia is deprecated** (now a learning resource, not a library).
- **Lint/format**: default **ESLint 10 flat config** (`eslint.config.ts`; `.eslintrc` is removed) + typescript-eslint `recommendedTypeChecked` + Prettier. Use **Biome 2** as one tool when simplicity beats rule depth (its type-aware rules are partial: `noFloatingPromises` catches ~85% of what typescript-eslint finds, as of Biome 2.1). Use **Oxlint** with type-aware linting when lint time hurts on a large repo (it tracks TS 7).
- **Tests**: **Vitest 5**, **Playwright**, **MSW**, Testing Library.

## Conventions
### Where code runs: the front-end/back-end split
The browser is an untrusted client that the user fully controls. Anything in the bundle (code, env vars with `VITE_`/`NEXT_PUBLIC_`/`PUBLIC_` prefixes, source maps) is public.
- **Server only**: authentication and **every authorisation decision**; authoritative validation; prices, totals, discounts, quotas, entitlements, game currency and other business rules; secrets and calls to third-party APIs that need credentials; anything that sends email or money; ID generation for security-relevant records.
- **Client**: rendering, routing, UX validation (the same shared schema, for instant feedback only), optimistic UI that the server response confirms or rolls back, caching server state.
- A hidden button is not access control. Every endpoint, Server Action and route handler re-checks authn **and** authz itself, because each is directly POST-able. A page-level check does not protect the actions on that page.
- **SSR frameworks**: put all DB/secret access in a `server-only` **Data Access Layer** that checks authz and returns minimal DTOs. Never pass raw DB rows to client components or return them from Server Actions. Only the DAL reads `process.env` secrets. `proxy.ts` (Next 16's renamed middleware) is for routing and coarse redirects, never the only auth check.
- **Tokens in SPAs** (RFC 10017, the OAuth browser-based apps BCP, published 2026): use the **BFF pattern**. The server is the OAuth confidential client, keeps tokens server-side and gives the browser only an `HttpOnly` session cookie. **No access or refresh tokens in `localStorage`/`sessionStorage`**, because any XSS can read them. A browser-only OAuth client is the least-secure option; accept it only with an ADR. Per RFC 9700: authorization code + PKCE, no implicit grant, and rotate or sender-constrain refresh tokens.
- Sessions: for first-party web apps, prefer opaque server-side sessions over JWTs-as-sessions (revocable, smaller). Cookie: `__Host-` prefix, `HttpOnly`, `Secure`, `SameSite=Lax` (or `Strict` if UX allows), `Path=/`.

### Code
- No `any`: use `unknown` and narrow. Types vanish at runtime, so **parse** untrusted data (request input, third-party responses, `JSON.parse`, `localStorage`, env) with a schema, and use only the parsed output.
- One schema per contract, shared by client and server so the contract can't drift. Write schemas (what the server accepts) are separate from read DTOs (what it returns). Never spread a request body into an ORM call (mass assignment).
- No floating promises (lint rule on). Async errors flow to one error handler that logs and returns a safe response.
- Config: one module parses `process.env` with Zod at startup and fails fast. Nothing else reads `process.env`.
- Money: integer minor units (or a decimal library), never floats. Time: store UTC/ISO 8601 and format in the UI.
- React: state close to use. Server state via TanStack Query or framework loaders, not ad hoc `useEffect` fetching. Don't hand-memoise by default (React Compiler 1.0 handles it if enabled). Use semantic HTML and keyboard-reachable controls.

### Designing your API
- Resource-oriented REST with correct methods and status codes (`201` + `Location`, `204`, `404` for resources the caller may not see, `409` conflicts, `422` validation). Use RPC-style Server Actions or tRPC only when the API has exactly one first-party client.
- **Errors**: RFC 9457 Problem Details (`application/problem+json`: `type`, `title`, `status`, `detail`, plus field errors and a request ID). No stack traces or SQL text.
- **Contract**: shared Zod schemas suffice for a private SPA+API. Publish **OpenAPI** generated from the schemas (`@hono/zod-openapi`, Fastify type providers, `z.toJSONSchema`) when anyone else consumes the API.
- **Pagination**: cursor-based for feeds and large or changing lists; offset is fine for small admin tables. Always cap `limit`.
- **Versioning**: none for an API deployed in lockstep with its only client. For external consumers: additive changes only, a `/v2` prefix for breaking changes, and announce removal with `Deprecation` (RFC 9745) and `Sunset` (RFC 8594) headers.
- **Idempotency**: POSTs that charge, send or create externally visible things accept an `Idempotency-Key` header (Stripe's convention; the IETF draft expired, so it is not a standard). Store key + response for ~24h and return the stored response on replay.
- **Limits**: body-size limit, request timeout, rate limit per user/key/IP on auth and expensive routes (`429` + `Retry-After`).

### Calling other APIs
- Every outbound call has a timeout (`fetch(url, { signal: AbortSignal.timeout(ms) })`). Node's fetch has no useful default.
- Retry **only idempotent** requests (GET/PUT/DELETE, or POST with an idempotency key), only on network errors, `408`, `429` and `502/503/504`. Use capped exponential backoff with **full jitter** (~3 attempts), honour `Retry-After` (e.g. Microsoft Graph throttling), and retry at one layer only.
- Add a circuit breaker only for a dependency with sustained traffic, a real fallback and observed flakiness. Otherwise timeouts + bounded retries are enough.
- One typed client module per vendor: credentials from config, responses schema-validated (OWASP API10, unsafe consumption), concurrency capped to the vendor's quota.
- Fetching user-supplied URLs is SSRF (API7): allow-list hosts, block private/link-local IPs after DNS resolution, don't follow redirects blindly.

### Background work and caching
- Add a queue only when work is slow (seconds or more), must survive restarts, or needs retries or scheduling. Before that: do it in the request, or use platform cron. Queue choice: a Postgres-backed queue (pg-boss, Graphile Worker) if you already run Postgres; BullMQ if you already run Redis. Jobs are at-least-once, so make handlers idempotent.
- Caching order: HTTP caching first (hashed assets `immutable`; `index.html` `no-cache`; per-user responses `private`/`no-store`, **never CDN-cached**), then client cache (TanStack Query), then a server cache (Redis) only after measuring. Cache keys include tenant/user.

## Testing
- `pnpm test` (Vitest); `pnpm exec playwright test` for e2e; `pnpm typecheck` = `tsc --noEmit`.
- Unit-test logic and schemas. Integration-test API routes in-process (`app.request()` in Hono, `fastify.inject()`) against a real throwaway DB (SQLite file or Postgres in Docker) rather than mocked repositories. Run Playwright e2e only on critical journeys (sign-in, checkout, the core task).
- **Authz tests are mandatory for every protected route**: unauthenticated → 401; user B accessing user A's resource → 404/403; a non-admin on admin actions → 403. These catch the #1 risk (OWASP A01, API1).
- Mock the network at the HTTP layer (MSW), not by stubbing your own modules. Test retry/timeout paths with MSW delays and 429/503 responses.
- Webhook handlers: test a valid signature, a bad signature, a stale timestamp and duplicate delivery.

## Security
Map findings to OWASP Top 10:2025 / API Security Top 10:2023. ASVS 5.0 Level 1 is the bar for a public app; Level 2 for SaaS handling personal or payment data.
- **Input**: schema-validate body, query, params and headers server-side. Use parsed output only. Reject `__proto__`/`constructor` keys via the schema (prototype pollution) and avoid deep-merging untrusted objects.
- **Authz** (A01/API1/API3/API5): check object ownership and tenant on every access, in the data layer. Return only the fields the caller may see.
- **Injection**: parameterised queries via the ORM/query builder or tagged-template SQL; never string-built SQL, `eval`, `new Function` or `child_process` with a shell and user input.
- **XSS**: rely on React escaping. No `dangerouslySetInnerHTML`/`innerHTML` with untrusted data (DOMPurify if unavoidable). Validate URL schemes on user-supplied `href` (`javascript:`).
- **CSP** (anything with users or auth): SSR uses a strict nonce-based policy: `script-src 'nonce-…' 'strict-dynamic'; object-src 'none'; base-uri 'none'; frame-ancestors 'self'`. A Vite SPA build normally has no inline scripts, so `script-src 'self'` works; verify on the built `index.html`. Roll out with `Content-Security-Policy-Report-Only` first. Other headers come from `@fastify/helmet` or Hono `secureHeaders`: HSTS, `X-Content-Type-Options: nosniff`, `Referrer-Policy`.
- **CSRF** (cookie-authenticated mutations only): reject cross-site unsafe requests using `Sec-Fetch-Site`/`Origin` (Hono `csrf()`, Next Server Actions do this built-in), with SameSite cookies as defence in depth. JSON-only endpoints should require `Content-Type: application/json`. Header/API-key auth needs no CSRF defence.
- **CORS**: none needed when same-origin. Otherwise an explicit origin allow-list, never reflecting `Origin` or using `*` with credentials.
- **Passwords** (only if you can't delegate): Argon2id via a maintained library. Compare secrets with `crypto.timingSafeEqual`.
- **Webhooks in**: verify the HMAC over the **raw body** before parsing (vendor SDK or Standard Webhooks), constant-time compare, reject timestamps older than ~5 min, dedupe on event ID, ack fast and process async.
- **Node runtime**: set server `requestTimeout`/`headersTimeout`; never `insecureHTTPParser`; never `--inspect` in production; run behind a TLS-terminating proxy/platform.
- **Supply chain** (A03; npm worms such as Shai-Hulud, which re-emerged in Aug 2026, steal CI and npm credentials via install scripts):
  - Commit the lockfile. CI uses `pnpm install --frozen-lockfile` (or `npm ci`).
  - Keep pnpm's defaults (11+ / 12): `minimumReleaseAge` 1 day, dependency build scripts blocked (`strictDepBuilds`; allow specific packages in `allowBuilds`, never `dangerouslyAllowAllBuilds`), `blockExoticSubdeps`. For a SaaS, add `trustPolicy: no-downgrade` and use `minimumReleaseAgeExclude` only for urgent security patches.
  - **Provenance proves where a package was built, not that it is safe**: the Aug 2026 worm published with valid provenance from the victim's own CI. A release cooldown and blocked install scripts are what actually helped.
  - Renovate/Dependabot with a cooldown, `pnpm audit` in CI, check new package names for typosquats, and prefer fewer dependencies.
  - Publishing to npm: **trusted publishing (OIDC) from CI**, no long-lived tokens (classic tokens were revoked in Dec 2025). In GitHub Actions: pin third-party actions to commit SHAs, least-privilege `permissions:`, no `pull_request_target` that checks out PR code.
- **Framework patches**: SSR/RSC frameworks have had critical unauthenticated RCEs (React2Shell, CVE-2025-55182, CVSS 10, Dec 2025; another Next.js out-of-band fix in Sept 2026). Production apps on Next.js or React Router subscribe to their security advisories and patch within days.

## Release
1. CI on every PR: frozen install → typecheck → lint → unit/integration tests → build → Playwright on critical journeys (against a preview deployment if the platform offers one).
2. DB migrations are **expand/contract**: backward-compatible with the currently running code, applied as a separate step before the deploy. Destructive changes ship in a later release.
3. Deploy an immutable artifact. Static sites/SPAs go to a static host/CDN. APIs go to a platform or container: slim Node LTS base, non-root, `node dist/main.js` (or `node src/main.ts`) directly rather than `npm start`, so `SIGTERM` reaches the app. Handle `SIGTERM` gracefully. Secrets live in the platform's secret store, not the repo or image.
4. Smoke-test production (health endpoint + one critical journey). Roll back by redeploying the previous artifact.
5. Observability, in proportion: static/personal apps need platform logs + error tracking (source maps uploaded privately, not served publicly). Production APIs: structured JSON logs (pino) with request IDs and no secrets/PII, plus alerts on error rate and latency. Add **OpenTelemetry** (Node traces and metrics are stable; logs and browser are not) once there is more than one service or a latency SLO to defend.

## Common pitfalls
- Trusting TS types for runtime data, or using the raw request body after validating it
- Authz only in the UI, page or `proxy.ts`; Server Actions/route handlers left unchecked
- Returning whole DB rows to the client (leaks hashes, emails, internal flags)
- Secrets in `VITE_`/`NEXT_PUBLIC_` vars or public source maps
- Tokens in `localStorage`
- CDN caching an authenticated response
- Retrying non-idempotent POSTs; no timeout on outbound fetch; ignoring `Retry-After`
- Floating promises and unhandled rejections crashing Node
- `enum`/parameter properties breaking Node type-stripping; `paths` aliases that only work in the bundler
- ESM/CJS mix-ups; missing `.ts` extensions under `nodenext`
- `useEffect` dependency loops; float money; local-time `Date` bugs
- Over-building: workspaces, queues, Redis, microservices or OTel before a concrete need

## References
Last verified 2026-10-06. Re-verify versions and status lines before relying on them.
- TypeScript 7.0 / 6.0: https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/ · https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/
- Node release schedule: https://github.com/nodejs/Release · https://nodejs.org/en/blog/announcements/evolving-the-nodejs-release-schedule
- Node type stripping: https://nodejs.org/api/typescript.html · security best practices: https://nodejs.org/en/learn/getting-started/security-best-practices
- pnpm 11/12 / supply chain: https://pnpm.io/blog/releases/11.0 · https://pnpm.io/supply-chain-security · https://github.com/pnpm/pnpm/releases
- npm: https://github.blog/changelog/2026-07-08-npm-install-time-security-and-gat-bypass2fa-deprecation/ · https://github.blog/changelog/2025-12-09-npm-classic-tokens-revoked-session-based-auth-and-cli-token-management-now-available/
- ESLint 10: https://eslint.org/blog/2026/02/eslint-v10.0.0-released/ · Oxlint type-aware: https://oxc.rs/blog/2026-07-22-type-aware-linting-stable · Biome 2: https://biomejs.dev/blog/biome-v2/
- Vite: https://vite.dev/blog/ · Vitest: https://vitest.dev/blog · React 19.2 / Compiler: https://react.dev/blog
- Next.js data security: https://nextjs.org/docs/app/guides/data-security · React2Shell: https://react.dev/blog/2025/12/03/critical-security-vulnerability-in-react-server-components
- Zod 4: https://zod.dev/v4 · Drizzle: https://github.com/drizzle-team/drizzle-orm/releases · Prisma 7: https://pris.ly/prisma-7-blog
- Auth.js → Better Auth: https://better-auth.com/blog/authjs-joins-better-auth
- RFC 10017 (OAuth browser-based apps): https://www.rfc-editor.org/info/rfc10017/ · RFC 9700: https://www.rfc-editor.org/rfc/rfc9700.html
- RFC 9457: https://www.rfc-editor.org/rfc/rfc9457.html · RFC 9745: https://www.rfc-editor.org/info/rfc9745 · Idempotency-Key draft (expired): https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/
- OWASP Top 10:2025: https://top10.owasp.org/2025 · API Top 10:2023: https://owasp.org/API-Security/ · ASVS 5.0: https://github.com/OWASP/ASVS
- OWASP CSRF / CSP cheat sheets: https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html · https://cheatsheetseries.owasp.org/cheatsheets/Content_Security_Policy_Cheat_Sheet.html
- Retries/backoff: https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter · Standard Webhooks: https://www.standardwebhooks.com/
- OpenTelemetry JS: https://opentelemetry.io/docs/languages/js/
