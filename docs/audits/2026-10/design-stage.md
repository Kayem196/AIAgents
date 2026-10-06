# Audit: design stage (product-analyst, scope-guardian, architect)

Audit date: 2026-10-06. Files: `plugins/devpipe/agents/{product-analyst,scope-guardian,architect}.md`.
Contracts preserved: `docs/pipeline/` paths, US-/AC-/ADR- ID schemes, `ADR-NNN-<slug>.md` naming, all "Return to the orchestrator" blocks verbatim, section names other agents depend on (Trust boundaries, Interfaces / contracts, Folder layout, Traceability, Delivery risks, MVP definition, Scope traps, Size estimate, `ASSUMPTION:` marker, Open questions).

## Verdicts (before)

| File | Verdict before | Summary |
|---|---|---|
| product-analyst.md | **Adequate generalist, not specialist-grade** | Sound structure and good "testable criteria" instinct, but no project-type adaptation (admin automation treated like a consumer app), no outcome/success measures, NFRs unstructured, no constraint elicitation (privacy, children, accessibility, platform policy), Gherkin limits not acknowledged, and the game section missed the economy, FTUE, devices and every current Roblox policy constraint (maturity labels, paid random item rules, PolicyService). |
| scope-guardian.md | **Good intent, corporate-flavoured mechanics** | Strong "default to cutting" stance. Missing appetite/fixed-time thinking, any Must/Should contingency, walking skeleton, value risk (is it fun or used at all?), running-cost/maintenance risk for a solo owner, and uncertainty in estimates. The T-shirt sizes were undefined, so they meant nothing across projects. |
| architect.md | **Too thin for its importance** | Right attitude ("boring tech", fewer components) but under 45 lines with no responsibility allocation, API design rules, external-API resilience guidance, failure modes, proportionality decision guide, data ownership/consistency/retention, observability or secrets guidance, currency verification beyond "check it's maintained", or domain knowledge (Roblox authority, BFF, Graph identity). ADR template was pre-MADR. The "Mermaid C4-style" instruction was vague. |

## Findings

### product-analyst
| # | Class | Finding | Source |
|---|---|---|---|
| P1 | Missing | No project-type classification. IT automation's "users" (operator, approver, affected objects, auditor) and change-control needs (standard vs normal change) were absent. | ITIL 4 change enablement types: https://itsm.tools/change-enablement/ |
| P2 | Missing | No outcome framing or success measures; outputs only. Jobs-to-be-done framing is absent. | JTBD: https://www.christenseninstitute.org/theory/jobs-to-be-done/ |
| P3 | Missing | Stories not checked against INVEST (esp. Valuable / vertical slices; technical "stories" not excluded). | Bill Wake, INVEST (2003): https://xp123.com/invest-in-good-stories-and-smart-tasks/ |
| P4 | Missing | Gherkin guidance lacked declarative style, unhappy paths, example tables and its limits (cannot express "fun"/"feel"; manual checks needed). | Cucumber, Writing better Gherkin: https://cucumber.io/docs/bdd/better-gherkin/ |
| P5 | Outdated / missing | NFR list was ad hoc. ISO/IEC 25010:2023 has 9 characteristics (adds Safety; Usability → Interaction capability; Portability → Flexibility). Used now as a prompt list with scenario-form targets, explicitly not "list all nine". | https://iso25000.com/index.php/en/iso-25000-standards/iso-25010 ; ISO abstract (9 characteristics): https://www.iso.org/standard/78176.html |
| P6 | Missing | No constraint elicitation: personal data/GDPR, children (COPPA amended rule, compliance 22 Apr 2026), accessibility (WCAG 2.2 AA; EAA applies since 28 Jun 2025, micro-enterprise services exempt), platform policy. | WCAG 2.2: https://www.w3.org/TR/WCAG22/ ; COPPA: https://www.ashurstperkinscoie.com/en/insights/ftc-finally-publishes-amended-coppa-rule-compliance-deadlines-set/ ; EAA: https://www.taylorwessing.com/en/interface/2025/accessibility/key-eu-accessibility-act-exemptions-and-the-challenges-they-pose |
| P7 | Missing (Roblox) | Maturity & Compliance Questionnaire is mandatory: unrated experiences are unplayable by the public; answers must be updated when content changes; Restricted = 18+ age-verified; social hangouts have higher age floors. | https://create.roblox.com/docs/production/promotion/content-maturity ; https://devforum.roblox.com/t/important-updates-unrated-experiences-and-changes-to-experience-pages/3899317 |
| P8 | Missing (Roblox) | Paid random items: all outcomes plus numeric odds shown before purchase; PolicyService gating for paid random items, subscriptions and links; no fake scarcity or false urgency. | https://create.roblox.com/docs/production/monetization/paid-random-items ; https://create.roblox.com/docs/production/monetization |
| P9 | Missing (Roblox) | Roblox Kids / Select accounts (launched June 2026) have separate publishing eligibility. Matters when the target audience is under 16. | https://devforum.roblox.com/t/alternate-publishing-requirements-for-roblox-kids-and-select/4630944 |
| P10 | Missing (games) | No economy (sources/sinks), FTUE, devices/input or success metrics. Roblox's AnalyticsService funnels (onboarding/progression/shop) are server-only, and its docs note most users are lost in onboarding. | https://create.roblox.com/docs/production/analytics/funnel-events |
| P11 | Missing | No guidance for agent/LLM projects (eval examples, cost budget, human approval points). | Owner's stated project types (brief) |
| P12 | Bloat risk | No proportionality instruction; an admin script would get the same heavyweight doc as a game. | Task brief |

### scope-guardian
| # | Class | Finding | Source |
|---|---|---|---|
| S1 | Missing | No appetite / fixed-time-variable-scope framing, which is the natural model for a solo developer with limited time. | Shape Up, ch. 3 "Set Boundaries": https://basecamp.com/shapeup/1.2-chapter-03 |
| S2 | Missing | No Must/Should split inside v1, so nothing acted as contingency. DSDM: Musts ≤ ~60% of effort. | DSDM MoSCoW (Agile Business Consortium): https://www.agilebusiness.org/?p=1907 |
| S3 | Missing | No walking skeleton (thin end-to-end slice through the real architecture). | Cockburn's definition, as quoted in https://henricodolfing.com/2018/04/start-your-project-with-walking-skeleton.html |
| S4 | Missing | Risk-first was implicit. Now: value / feasibility / running-cost risks, riskiest first, each with a timeboxed spike. | Shape Up hill chart, unknowns first: https://basecamp.com/shapeup/3.4-chapter-13 |
| S5 | Wrong-ish | "S/M/L/XL relative size" with no definition is not comparable across projects; there was also no uncertainty. Now defined in part-time calendar terms, with range, confidence and the spike that narrows it; XL is rejected by default. | Shape Up appetite (above) |
| S6 | Missing | Scope-trap list lacked owner-relevant traps: unattended automation auth, rollback in external systems, paid random items, admin GUI vs script, AI non-determinism, notifications. | Domain knowledge; Roblox PRI policy (P8) |
| S7 | Missing | No protection against cutting safety/legal/policy requirements (odds disclosure, filtering, erasure, audit evidence). | P7/P8 sources |
| S8 | Model | `sonnet` → `opus`. Scope decisions cascade into every later stage and the human only sees a 25-line summary at Gate A; the run is a short document, so cost is small. Matches agent-smith's rule (opus where mistakes cascade). | agents/agent-smith.md |

### architect
| # | Class | Finding | Source |
|---|---|---|---|
| A1 | Missing | No client/server responsibility allocation. Added a required table and rules (server: authz, validation of record, economy, secrets, third-party calls, idempotency, audit; client: UX, optimistic updates). | Principle; the Roblox and web stack packs already assume it |
| A2 | Missing | No BFF guidance. RFC 10017 (OAuth 2.0 for Browser-Based Applications, BCP 212, published 2026) ranks BFF most secure. Added "cookie session for first-party SPA; BFF when tokens are needed; tokens in JS need an ADR". | https://www.rfc-editor.org/info/rfc10017 ; https://datatracker.ietf.org/doc/draft-ietf-oauth-browser-based-apps/ |
| A3 | Missing | API design: contract-first (OpenAPI 3.2 released Sep 2025, or shared Zod/Pydantic), RFC 9457 errors, pagination, versioning restraint, idempotency keys (IETF draft-07, still draft), 429 plus Retry-After, async 202 status resource. | https://www.rfc-editor.org/rfc/rfc9457.html ; https://spec.openapis.org/oas/v3.2 ; https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/ ; https://learn.microsoft.com/en-us/azure/architecture/patterns/async-request-reply |
| A4 | Missing | External API consumption: timeouts, retry only transient and idempotent calls, backoff with jitter, a single retry layer (3×3=9 amplification), Retry-After, rate-limit budgeting, delta/notifications over polling, Graph `$batch` sub-requests not auto-retried. | https://learn.microsoft.com/en-us/azure/well-architected/design-guides/handle-transient-faults ; https://learn.microsoft.com/en-us/graph/throttling |
| A5 | Missing / over-engineering guard | Circuit breakers only when justified; Microsoft lists explicit "not suitable when" cases. | https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker |
| A6 | Missing | Webhook receipt: signature over raw body, timestamp/replay window, de-dup by ID, fast 2xx, at-least-once. | https://www.standardwebhooks.com/ |
| A7 | Missing | Proportionality decision table (modular monolith default; when queues, caches, CQRS, NoSQL, GraphQL or services are justified; never K8s for solo). | Fowler, MonolithFirst: https://martinfowler.com/bliki/MonolithFirst.html ; McKinley, Choose Boring Technology: https://mcfunley.com/choose-boring-technology |
| A8 | Outdated | ADR template was "Context / Options / Decision / Consequences". Updated to MADR 4.0.0 (Sep 2024) shape including Decision Drivers and Confirmation, and limited ADRs to costly-to-reverse decisions. | https://adr.github.io/madr/ |
| A9 | Vague | "flowchart or C4-style" → C4 levels 1-2 (context plus container) by default, component only when needed, per c4model.com ("context and container diagrams are sufficient for most teams"). | https://c4model.com/diagrams |
| A10 | Missing | Quality-attribute drivers and trade-off ranking; Well-Architected pillars as a check, not a section each (AWS 6 pillars, Azure 5). arc42 sections 1, 2, 9, 10 and 11 informed the new Drivers and Risks sections (arc42 is tailorable). | https://docs.aws.amazon.com/wellarchitected/latest/framework/the-pillars-of-the-framework.html ; https://learn.microsoft.com/en-us/azure/well-architected/pillars ; https://arc42.org/overview |
| A11 | Missing | Data design: single owner, atomic invariants, expand/contract migrations, retention and deletion, backups. Roblox right-to-erasure (webhook or RTBF deletion templates). | https://create.roblox.com/docs/cloud/webhooks/automate-right-to-erasure |
| A12 | Missing | Observability proportionate. OTel logs SDK is still "Development" for JS and Python (traces and metrics stable), so the agent keeps normal structured loggers there. | https://opentelemetry.io/status/ |
| A13 | Missing | Config/secrets per 12-factor, validated at startup. | https://12factor.net/ |
| A14 | Missing (Roblox) | Server Authority (Workspace.AuthorityMode = Server, prediction and rollback; forces NextGen replication, Input Action System, BindToSimulation, StreamingEnabled) is a structural choice needing an ADR. DataStore budgets, 4 MB/key, storage quota (500 MB + 1 MB per lifetime user); HttpService outbound only, 500 req/min/server; ProfileStore session locking. | https://create.roblox.com/docs/projects/server-authority ; https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits ; https://create.roblox.com/docs/cloud-services/http-service ; https://devforum.roblox.com/t/profilestore-save-your-player-data-easy-datastore-module/3190543 |
| A15 | Missing (M365) | Identity: prefer delegated for interactive runs, managed identity, then certificate, and never client secrets; Exchange RBAC for Applications replaces Application Access Policies; Sites.Selected. | https://learn.microsoft.com/en-us/entra/identity-platform/security-best-practices-for-app-registration ; https://learn.microsoft.com/Exchange/permissions-exo/application-rbac |
| A16 | Weak | "Check it is maintained and say which version" → explicit currency procedure (official docs plus read-only registry queries, GA vs beta, a recorded Verified versions table, conflicts with stack.md resolved via ADR and flagged). | Task brief (stack packs age) |
| A17 | Missing | Revision runs for `ARCH-CHANGES` had no instruction. Now the agent reads 04-threats.md and records where each TH-xx is addressed. | skills/ship/SKILL.md stage 4 |
| A18 | Tools/model | Kept `opus`. Kept Bash (needed for registry version queries); its use is restricted in the Rules to read-only inspection. | — |

## Changes applied
- **product-analyst.md** (45 → 96 lines): project-type classification; job statement plus success measures in "Problem & goal"; INVEST; acceptance-criteria guidance (declarative, unhappy paths, example tables, `(manual)` tag for unverifiable-by-Gherkin qualities); ISO 25010:2023 prompt list with scenario-form NFRs and "testable NFR → also an AC" for traceability; constraint elicitation (privacy, children, WCAG 2.2 AA, EAA, platform and org policy, verify with web); Game design section (experience goal, 3-scale loop, FTUE, economy sinks, multiplayer and trading, devices, honest monetisation, metrics) plus Roblox realities (maturity labels, Kids/Select, paid random items, PolicyService, filtering, no PII or off-platform); Operations section for admin automation (operator, approver with standard/normal change, blast radius, auditor evidence, dry-run, re-run, undo); agent/LLM note; question cap. Description updated. Tools and model unchanged.
- **scope-guardian.md** (40 → 71 lines): solo/appetite mindset, no ceremony; Flags; Appetite; Must/Should within v1 with the ~60% rule; Walking skeleton; value, feasibility and running-cost risks with timeboxed spikes; defined T-shirt sizes with range, confidence and the narrowing spike; expanded scope-trap catalogue; rule against cutting safety/legal/policy requirements; breadth-over-quality rule. Model sonnet → opus. Tools unchanged (no web needed).
- **architect.md** (44 → 117 lines): principal-engineer mindset (reversibility, innovation tokens); a 5-step method; output expanded from 8 to 13 sections (drivers, responsibility allocation, external integrations, failure modes, verified versions, risks added, all existing names kept); MADR-4 ADRs scoped to costly decisions; sections on responsibility allocation (incl. BFF/RFC 10017), API design, consuming external APIs, a proportionality table, data/observability/config, domain notes (Roblox, web, Python, PowerShell/Graph), currency verification; revision-run rule. Tools and model unchanged.

## Deliberately NOT added (and why)
- **Full arc42 template or one section per Well-Architected pillar**: ceremony for solo projects; used as lenses only.
- **C4 component/code diagrams by default**: c4model.com itself says context plus container suffice for most teams.
- **Microservices, Kubernetes, event sourcing, sagas, service mesh playbooks**: the table says when (rarely); detailing them would invite use.
- **RateLimit / RateLimit-Policy headers**: still an IETF draft (draft-11, May 2026); `429` plus `Retry-After` (RFC 9110) is enough. https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-ratelimit-headers
- **Mandatory OpenAPI for every API**: shared Zod/Pydantic schemas are the contract when client and server share a repo; OpenAPI only for external consumers or codegen.
- **Story points, velocity, RACI, Monte Carlo forecasting**: no value for one person; ranges plus a spike are the honest minimum.
- **Exhaustive regulation lists** (CCPA, HIPAA, PCI DSS…): replaced with trigger questions plus "verify with web"; the owner's projects rarely hit them, and the agent can research when triggered.
- **Roblox creator-economics details** (Creator Rewards, wallet, ads formats, cross-experience sales change): business, not requirements; they would age quickly.
- **New `NFR-xx` ID scheme**: would change a shared contract (see proposals).

## Proposals for files I don't own
1. **planner.md**: (a) build the `Walking skeleton` named in 02-scope.md immediately after T-001; (b) order **Should** stories after all Musts so they can be dropped if the appetite overruns; (c) every AC tagged `(manual)` gets manual steps in its test plan; (d) cover the architecture's "Failure modes" rows with tasks or tests; (e) one task early to stand up the "External integrations" adapter seams that are delivery risks.
2. **ship/SKILL.md, Gate A**: also present the **Appetite**, the Must/Should split and the walking skeleton (all now in 02-scope.md). **Gate B**: include the "Verified versions" exceptions (stack-pack conflicts) and any ADR proposing Roblox Server Authority or a BFF.
3. **Contract proposal (orchestrator plus planner owners)**: introduce optional `NFR-xx` IDs in 01-requirements.md and include them in the planner's Coverage table. Until then, product-analyst duplicates testable NFRs as ACs (applied).
4. **threat-modeler.md**: read 03-architecture.md's new **Responsibility allocation**, **External integrations** and **Failure modes** sections. Allocation rows on the client side for anything security-relevant are prime ARCH-CHANGE candidates, and webhook/third-party rows map directly to spoofing, tampering and DoS threats.
5. **security-auditor.md**: add inbound webhook checks (signature over raw body, timestamp window, de-dup) and "Retry/timeouts present on every external call" to the boundary sweep.
6. **test-engineer.md**: an AC tagged `(manual)` → `manual-verification-needed` with the AC's explicit pass criteria.
7. **stacks/typescript.md**: add RFC 9457 problem details as the error shape; mention the BFF/RFC 10017 pattern under Auth; note `Idempotency-Key` for side-effecting POSTs.
8. **stacks/luau.md**: (a) name ProfileStore explicitly as the session-locking default; (b) add Server Authority (`Workspace.AuthorityMode`) as an option for competitive games, with its constraints; (c) DataStore storage quota (500 MB + 1 MB/lifetime user) and 4 MB/key; (d) PolicyService gating for paid random items, subscriptions and links, plus odds disclosure; (e) the Release step should say unrated experiences are **unplayable** by the public (not just "update if content changed"); (f) right-to-erasure handling (RTBF deletion templates or webhook).
9. **stacks/powershell.md**: Security section: app-only auth via managed identity, then certificate, never client secrets (Entra guidance); Exchange RBAC for Applications instead of Application Access Policies; `Sites.Selected` for SharePoint; Graph `$batch` throttled sub-requests need manual retry.
10. **stacks/python.md**: note OTel logs SDK is not yet stable for Python; use stdlib logging/structlog with trace-ID correlation.

## Sources (all relied on)
- ISO/IEC 25010:2023: https://www.iso.org/standard/78176.html ; https://iso25000.com/index.php/en/iso-25000-standards/iso-25010
- WCAG 2.2: https://www.w3.org/TR/WCAG22/
- EAA: https://www.taylorwessing.com/en/interface/2025/accessibility/key-eu-accessibility-act-exemptions-and-the-challenges-they-pose
- COPPA amendments: https://www.ashurstperkinscoie.com/en/insights/ftc-finally-publishes-amended-coppa-rule-compliance-deadlines-set/
- INVEST: https://xp123.com/invest-in-good-stories-and-smart-tasks/
- Gherkin: https://cucumber.io/docs/bdd/better-gherkin/
- JTBD: https://www.christenseninstitute.org/theory/jobs-to-be-done/
- ITIL 4 change types: https://itsm.tools/change-enablement/
- Roblox: content maturity https://create.roblox.com/docs/production/promotion/content-maturity ; unrated https://devforum.roblox.com/t/important-updates-unrated-experiences-and-changes-to-experience-pages/3899317 ; Kids/Select https://devforum.roblox.com/t/alternate-publishing-requirements-for-roblox-kids-and-select/4630944 ; paid random items https://create.roblox.com/docs/production/monetization/paid-random-items ; monetization https://create.roblox.com/docs/production/monetization ; funnels https://create.roblox.com/docs/production/analytics/funnel-events ; server authority https://create.roblox.com/docs/projects/server-authority ; data store limits https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits ; HttpService https://create.roblox.com/docs/cloud-services/http-service ; erasure https://create.roblox.com/docs/cloud/webhooks/automate-right-to-erasure ; ProfileStore https://devforum.roblox.com/t/profilestore-save-your-player-data-easy-datastore-module/3190543 ; RDC26 https://devforum.roblox.com/t/rdc26-what-we-announced/4865880
- Shape Up: https://basecamp.com/shapeup/1.2-chapter-03 ; https://basecamp.com/shapeup/3.4-chapter-13
- MoSCoW/DSDM: https://www.agilebusiness.org/?p=1907
- Walking skeleton: https://henricodolfing.com/2018/04/start-your-project-with-walking-skeleton.html
- RFC 9457: https://www.rfc-editor.org/rfc/rfc9457.html ; RFC 10017: https://www.rfc-editor.org/info/rfc10017 ; OpenAPI 3.2: https://spec.openapis.org/oas/v3.2
- Idempotency-Key draft: https://datatracker.ietf.org/doc/draft-ietf-httpapi-idempotency-key-header/ ; RateLimit draft: https://datatracker.ietf.org/doc/html/draft-ietf-httpapi-ratelimit-headers
- Azure: transient faults https://learn.microsoft.com/en-us/azure/well-architected/design-guides/handle-transient-faults ; circuit breaker https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker ; async request-reply https://learn.microsoft.com/en-us/azure/architecture/patterns/async-request-reply ; WAF pillars https://learn.microsoft.com/en-us/azure/well-architected/pillars
- AWS WAF pillars: https://docs.aws.amazon.com/wellarchitected/latest/framework/the-pillars-of-the-framework.html
- Graph throttling: https://learn.microsoft.com/en-us/graph/throttling ; Entra app security: https://learn.microsoft.com/en-us/entra/identity-platform/security-best-practices-for-app-registration ; Exchange RBAC for Apps: https://learn.microsoft.com/Exchange/permissions-exo/application-rbac
- Standard Webhooks: https://www.standardwebhooks.com/
- C4: https://c4model.com/diagrams ; arc42: https://arc42.org/overview ; MADR: https://adr.github.io/madr/
- MonolithFirst: https://martinfowler.com/bliki/MonolithFirst.html ; Boring tech: https://mcfunley.com/choose-boring-technology
- OpenTelemetry status: https://opentelemetry.io/status/ ; 12-factor: https://12factor.net/
