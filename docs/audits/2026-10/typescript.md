# Audit: stacks/typescript.md (Web / TypeScript)

Audited 2026-10-06 against primary sources. File after rewrite: 143 lines (budget ~230).

## Verdict (before)
**Sound but junior-to-mid level, and partly stale.** Nothing was dangerously wrong, but:
- it did not address the owner's key concern (the front-end/back-end responsibility split, BFF and token handling) beyond two lines;
- it said nothing about backend API design, outbound API calls, webhooks, jobs or caching;
- it predated TS 6/7, Node type-stripping, pnpm 11 / npm 12 secure defaults, ESLint 10, RFC 10017, and the 2025–26 npm worm lessons;
- it gave one fixed recipe with no proportionality guidance (static site vs SPA+API vs SaaS), so a solo project would get the same treatment as a SaaS.

## Findings

### Wrong
| # | Finding | Source |
|---|---|---|
| W1 | "keep install scripts blocked unless needed (pnpm's default)" was half-right. pnpm 10 blocked them, but the configuration keys changed: pnpm 11 removed `onlyBuiltDependencies` etc. in favour of `allowBuilds` and made `strictDepBuilds` default true. Agents following old blog posts would write dead config. | https://pnpm.io/blog/releases/11.0 · https://pnpm.io/settings/build |
| W2 | "Run database migrations as a separate, reversible step" assumes migrations can be reversed. Destructive migrations can't be. Current practice is expand/contract (backward-compatible with running code). | Industry practice; replaced with expand/contract |
| W3 | Implied `SameSite` cookies are a sufficient CSRF control. OWASP now positions Fetch Metadata (`Sec-Fetch-Site`) / Origin checks as primary for modern browsers, with SameSite as defence in depth. | https://cheatsheetseries.owasp.org/cheatsheets/Cross-Site_Request_Forgery_Prevention_Cheat_Sheet.html |

### Outdated
| # | Finding | Source |
|---|---|---|
| O1 | No TS version guidance. TS 7.0 (native Go) shipped 2026-07-08 as `typescript`, but it has **no programmatic API until 7.1**, so typescript-eslint typed linting and Volar tools (Vue/Astro/Svelte/Angular/MDX) still need TS 6. TS 6 made `strict` default, `types: []` default, `module: esnext` default; TS 7 removes `baseUrl`, `node10`, `es5`, `outFile`. | https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/ · https://devblogs.microsoft.com/typescript/announcing-typescript-6-0/ · https://github.com/typescript-eslint/typescript-eslint/issues/12518 |
| O2 | "Node.js current LTS" with no detail. Node 24 is Active LTS; 26 goes LTS 2026-10-28; 22 EOL 2027-04-30; from Node 27 there is one major per year and all releases are LTS. | https://github.com/nodejs/Release · https://nodejs.org/en/blog/announcements/evolving-the-nodejs-release-schedule |
| O3 | Native type-stripping (stable in Node 24.12/25.2, on by default since 22.18) removes the need for ts-node/tsx/build step for apps. Requires `erasableSyntaxOnly` (no enums or parameter properties), ignores tsconfig `paths`, doesn't type-check, and refuses TS in node_modules. | https://nodejs.org/api/typescript.html |
| O4 | ESLint 10 (Feb 2026) removed eslintrc entirely. Biome 2 has partial type-aware rules. Oxlint type-aware linting went stable in July 2026 and tracks TS 7. | https://eslint.org/blog/2026/02/eslint-v10.0.0-released/ · https://biomejs.dev/blog/biome-v2/ · https://oxc.rs/blog/2026-07-22-type-aware-linting-stable |
| O5 | Supply chain advice predates: pnpm 11 `minimumReleaseAge` default 1 day, `blockExoticSubdeps`, `trustPolicy`; npm 12 blocking lifecycle scripts by default (July 2026); npm classic tokens revoked (Dec 2025); trusted publishing; Aug 2026 Shai-Hulud wave published **with valid provenance**. | https://pnpm.io/supply-chain-security · https://github.blog/changelog/2026-07-08-npm-install-time-security-and-gat-bypass2fa-deprecation/ · https://github.blog/changelog/2025-12-09-npm-classic-tokens-revoked-session-based-auth-and-cli-token-management-now-available/ · https://venturebeat.com/security/the-shai-hulud-npm-worm-didnt-fake-its-security-check-it-earned-a-legitimate-one |
| O6 | Corepack not bundled from Node 25 on. Pin pnpm via `packageManager` + CI setup action. | https://github.com/nodejs/corepack (Node API doc now redirects there) |
| O7 | "Zod" unversioned. Zod 4 is stable (4.6 current) and implements Standard Schema; Valibot / `zod/mini` for client bundle size. | https://zod.dev/v4 |
| O8 | ORM list unqualified. Prisma 7 dropped the Rust engine; Drizzle stable is 0.45 with 1.0 still RC. | https://pris.ly/prisma-7-blog · https://github.com/drizzle-team/drizzle-orm/releases |

### Missing
| # | Finding | Source |
|---|---|---|
| M1 | **Front-end/back-end responsibility split**: what must be server-side (authz, pricing/business rules, secrets, credentialed third-party calls), what the client does (UX validation, optimistic UI). | OWASP Top 10:2025 A01 https://top10.owasp.org/2025 |
| M2 | **Token handling / BFF**. RFC 10017 (OAuth 2.0 for Browser-Based Apps, BCP, published 2026) ranks BFF > token-mediating backend > browser-only client. No tokens in web storage. Cookie `__Host-`, HttpOnly, Secure, SameSite. RFC 9700: PKCE, no implicit grant, refresh token rotation/sender-constraint. | https://www.rfc-editor.org/info/rfc10017/ · https://www.rfc-editor.org/rfc/rfc9700.html |
| M3 | **SSR/RSC security model**: Data Access Layer, `server-only`, DTOs, Server Actions are public POST endpoints and must re-authz, `proxy.ts` (Next 16 rename of middleware). | https://nextjs.org/docs/app/guides/data-security |
| M4 | **RSC framework RCEs**: React2Shell CVE-2025-55182 (CVSS 10) and a Sept 2026 Next.js out-of-band critical fix, so prod apps need a patch-within-days policy. | https://react.dev/blog/2025/12/03/critical-security-vulnerability-in-react-server-components · https://nextjs.org/blog/upcoming-nextjs-security-release-september-22-2026 |
| M5 | **API design**: RFC 9457 Problem Details, pagination, versioning only when there are external consumers, RFC 9745 Deprecation / RFC 8594 Sunset, OpenAPI only when someone else consumes it. | https://www.rfc-editor.org/rfc/rfc9457.html · https://www.rfc-editor.org/info/rfc9745 |
| M6 | **Idempotency keys**. Noted that the IETF Idempotency-Key draft has **expired** (not a standard; Stripe convention). | https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/ |
| M7 | **Outbound calls**: timeouts, retry only idempotent requests, backoff + full jitter, single retry layer, honour Retry-After, circuit breaker only when justified, validate responses (API10), SSRF (API7). | https://builder.aws.com/content/3EumjoZascWd1oZiEgL8ORlv3qE/timeouts-retries-and-backoff-with-jitter · https://owasp.org/API-Security/ |
| M8 | **Webhook verification**: raw body HMAC, timestamp tolerance, dedupe by ID, ack fast. | https://www.standardwebhooks.com/ |
| M9 | **Background jobs and caching** decision rules (when a queue is justified, at-least-once/idempotent handlers, never CDN-cache per-user responses). | Proportionality guidance |
| M10 | **Strict CSP** (nonce + `strict-dynamic`) vs SPA `script-src 'self'`; Report-Only rollout. | https://cheatsheetseries.owasp.org/cheatsheets/Content_Security_Policy_Cheat_Sheet.html |
| M11 | **Auth library currency**: Lucia deprecated (Mar 2025); Auth.js now maintained by Better Auth in security-fix mode, with Better Auth recommended for new projects; MSAL Node as a confidential client for Entra (owner's day job). | https://better-auth.com/blog/authjs-joins-better-auth |
| M12 | **Authz negative tests** as mandatory (A01/API1), webhook test cases, retry-path tests with MSW. | OWASP API Top 10:2023 |
| M13 | Node runtime hardening: server timeouts, no `insecureHTTPParser`, no inspector in prod, `timingSafeEqual`, prototype pollution. | https://nodejs.org/en/learn/getting-started/security-best-practices |
| M14 | **Observability in proportion**: OTel JS traces and metrics stable, logs and browser not. | https://opentelemetry.io/docs/languages/js/ |
| M15 | Server-to-server API shape (Roblox game servers / M365 automation calling a TS backend): no CSRF/CORS, use API keys/HMAC/client credentials. Relevant to the owner's mix. | Owner context |
| M16 | ASVS 5.0 level as the verification bar (L1 public, L2 SaaS with personal or payment data). | https://github.com/OWASP/ASVS |

### Over-engineered / bloat
| # | Finding |
|---|---|
| B1 | A pnpm workspace monorepo was the default for any front end + back end. Now: one package unless there are 2+ deployables; same-origin SPA + API needs no workspace and no CORS. |
| B2 | "Rate-limit auth and expensive endpoints" and "CSP" applied uniformly. These are now scoped (CSP for anything with users or auth; CSRF only for cookie-authenticated mutations). |
| B3 | Added an explicit "what you do not need" column per use case, plus an "Over-building" pitfall, so agents don't add queues/Redis/OTel/microservices without a driver. |

## Changes applied
- Rewrote `stacks/typescript.md` keeping all required headings; added `### Where code runs`, `### Code`, `### Designing your API`, `### Calling other APIs`, `### Background work and caching` sub-sections under Conventions, and a `## References` section (last verified 2026-10-06).
- Added a use-case → shape table (static, SPA+API, SSR, server-to-server, SaaS) at the top of Project layout.
- Version baseline (Node 24/26, TS 6/7 split, pnpm 11, Vite 8, React 19, Next 16, Fastify 5, Hono, Zod 4, Prisma 7, Drizzle 0.45/1.0-RC, ESLint 10, Biome 2, Oxlint, Vitest 5, Playwright), with the architect still confirming in an ADR.
- tsconfig guidance updated for TS 6/7 defaults and removals; Node type-stripping guidance.
- Security section restructured around OWASP Top 10:2025 / API Top 10:2023 with proportional scoping; supply chain rewritten for pnpm 11 / npm 12 / trusted publishing / provenance limits; framework-patch policy.
- Release: expand/contract migrations, immutable artifacts, signal handling, proportional observability.

## Deliberately NOT added (and why)
- **GraphQL, tRPC-by-default, microservices, Kubernetes, event sourcing**: over-engineering for the owner's projects. Mentioned only as "needs an ADR with a concrete driver".
- **Exhaustive security-header list / Permissions-Policy / COOP/COEP**: low marginal value; helmet/secureHeaders defaults cover it.
- **Trusted Types**: real but niche; strict CSP + React escaping is the proportionate default. Revisit for high-risk SaaS.
- **Node permission model (`--permission`), `--frozen-intrinsics`, `--disable-proto`**: Node itself flags some as experimental, and they are rarely proportionate for these projects.
- **IETF RateLimit headers**: still an Internet-Draft (rev 11, May 2026). `429` + `Retry-After` is the stable contract.
- **Exact minor versions everywhere**: they go stale. Kept majors only, with references for re-verification.
- **Bun/Deno as defaults**: viable, but the deploy-target and native-dependency risk outweighs the speed for this owner; ADR-only.
- **Specific queue products beyond two examples, Testcontainers, contract-testing tools (Pact)**: proportionality.
- **Temporal API**: browser/Node availability not verified as of today; kept "store UTC/ISO 8601".

## Proposals for files I don't own
1. **agents/architect.md**: add an explicit step: "Classify the project against the stack pack's use-case table (if present) and record the chosen shape in an ADR; anything from the 'do not need' column requires a concrete driver." This makes proportionality enforceable, not just advisory.
2. **agents/threat-modeler.md**: for web stacks, require each trust boundary to state *where* authz and business rules execute (server vs client), and add the token-storage decision (BFF vs other) as a mandatory TH- item when a browser holds any credential. Cite RFC 10017.
3. **agents/security-auditor.md**: step 4 says "Flag unpinned versions" and names `npm audit`. Add: check package-manager security config (pnpm `allowBuilds`/`minimumReleaseAge`/`strictDepBuilds`, npm `allowScripts`), CI action pinning and `permissions:`, and framework advisories for SSR/RSC frameworks. Note that provenance is not a safety signal.
4. **agents/test-engineer.md**: add a generic rule: "for every protected endpoint, include negative authz tests (unauthenticated, other-user, wrong-role)". This is stack-agnostic and maps to OWASP A01.
5. **agents/code-reviewer.md**: add a check for "client-side enforcement of a server-side rule" (pricing, authz, quotas computed or trusted from the client), since it applies equally to Luau (client vs server scripts) and web.
6. **skills/ship/SKILL.md, Stage 0**: when the TypeScript pack is chosen, ask one extra intake question: "Shape: static site / SPA + API / SSR app / server-to-server API / production SaaS?" and write the answer into `## Project overrides`. Cheap, and it steers every downstream agent.
7. **agents/agent-smith.md**: the stack-pack structure line should mention the optional `## References` section with a "last verified" date, so new packs stay re-verifiable.

## Sources (all)
See the `## References` section in the pack, plus:
- https://github.com/typescript-eslint/typescript-eslint/issues/12518 (typescript-eslint peer range <6.1 on TS 7 GA day)
- https://github.com/typescript-eslint/typescript-eslint/issues/10940 (TS 7 support tracking)
- https://venturebeat.com/security/the-shai-hulud-npm-worm-didnt-fake-its-security-check-it-earned-a-legitimate-one (Aug 2026 worm with valid provenance; secondary source, consistent with the GitHub changelogs)
- https://pnpm.io/settings/build (allowBuilds syntax, strictDepBuilds default)
- https://hono.dev/docs/middleware/builtin/csrf (Origin + Sec-Fetch-Site check)
- https://datatracker.ietf.org/doc/draft-ietf-httpapi-ratelimit-headers/ (still a draft)
- https://datatracker.ietf.org/doc/draft-ietf-oauth-browser-based-apps/ (→ RFC 10017)
