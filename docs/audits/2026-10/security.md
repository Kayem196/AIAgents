# Audit: security area (threat-modeler, security-auditor)

Date: 2026-10-06. Files owned: `agents/threat-modeler.md`, `agents/security-auditor.md`.

## Verdicts (before)

| File | Verdict | Summary |
|---|---|---|
| threat-modeler.md | **Sound core, not specialist-grade.** | Its STRIDE-at-boundaries, SR-as-testable-requirement, ARCH-CHANGE loop and accepted-risks sections were all right. Gaps: no sense of proportion (no risk tier); no technique selection (abuse cases, LINDDUN, attack trees); nothing on LLMs or agents; no requirements baseline (ASVS); no privacy or compliance triggers; no "did we do enough" check. Its threat table had no severity column, yet its return block reports "count of threats by severity", which is an internal contradiction. |
| security-auditor.md | **Right shape, thin method.** | The read-only rule, SR verification table and FAIL rule were good. Gaps: no audit method (taint review, authz matrix, business logic, config); no severity rubric; no evidence standard or false-positive discipline; no reachability for dependencies; no re-audit or fix-verification procedure, even though the orchestrator re-audits after T-9xx fixes; no quick-mode scoping. Its Bash rule did not forbid `npm audit fix` or installing tools. It allowed raw secrets to be pasted into a committed report. Its description said "stage 9" while SKILL.md calls it Stage 7. |

Tools and model: both remain right. Opus suits judgement-heavy work where mistakes cascade. The threat-modeler doesn't need Bash. The auditor needs Bash for scanners and tests, has no Edit, and has Write for its report only. Web tools let both agents verify advisories and platform guidance. No change made.

## Findings

### Wrong
1. **threat-modeler**: the return block asks for "count of threats by severity" but the table only had likelihood and impact, with no severity or derivation rule. Fixed: added a severity column derived from the OWASP Risk Rating matrix (source 14).
2. **security-auditor**: the description said "Pipeline stage 9"; SKILL.md says Stage 7. Fixed.
3. **security-auditor**: nothing stopped it writing secret values into `06-security-audit.md`, which is a committed file, so the report itself would leak them. Fixed: redact to file:line plus the first 4 characters.
4. **security-auditor**: "Use Bash for read-only analysis" did not exclude `npm audit fix`, installing scanners, or calls to real tenants. Fixed: these are now explicit prohibitions.
5. **security-auditor**: running CodeQL on private code breaches its licence. The CodeQL CLI is free only for OSI-licensed code on GitHub or for academic research (source 22). Added a caveat.

### Outdated or missing current guidance
6. **No Four Questions framing.** The Threat Modeling Manifesto and OWASP cheat sheet structure threat modelling around four questions, including "did we do a good enough job?" (sources 1, 2). Added as the method, with a validation step.
7. **STRIDE variant not specified.** Shostack: threats "show up in the interactions", while per-element is the beginner simplification (source 3; Microsoft TMT uses per-element, source 4). Now per interaction at boundary crossings, with per-element as a completeness check on data stores and privileged processes.
8. **No privacy method.** LINDDUN's seven categories (source 5) are now a quick pass, triggered only when other people's personal data is processed.
9. **No abuse cases or attack trees.** The OWASP cheat sheet assigns misuse cases to business-workflow abuse and attack trees to multi-step goals (source 2). Added, plus Roblox's own design questions such as "what if it fires 1,000 times a second" (source 18).
10. **No requirements baseline.** ASVS 5.0.0 (May 2025) has three levels: L1 is the minimum (~20%), L2 is "the target for most applications" (~50%), L3 is high-assurance. ASVS says to pick a level by risk analysis, tailor out irrelevant chapters, and cite requirements as `v5.0.0-x.y.z` (sources 6, 7). Added a "Security baseline" section that picks the level and does not copy requirements. Verified that the example ID v5.0.0-8.2.2 (IDOR/BOLA, L1) exists. MASVS (2.1, including MASVS-PRIVACY) applies for mobile (source 23).
11. **No LLM or agent threats**, though the owner builds agents. Added guidance grounded in the following, all designed on the assumption that the model can be fully hijacked:
    - OWASP LLM Top 10 2025: LLM01 prompt injection "unclear if there are fool-proof methods", LLM05 output handling, LLM06 excessive agency with least privilege, human approval and downstream authz, LLM07 and LLM10 (sources 8, 9, 10).
    - OWASP Top 10 for Agentic Applications 2026, published 2025-12-09: ASI01 goal hijack, ASI02 tool misuse, ASI04 supply chain, ASI05 code execution, ASI06 memory poisoning (sources 11, 12).
    - Willison's "lethal trifecta" (source 13).
    - Microsoft SDL for AI, 2026-02-03: AI collapses trust boundaries and adds entry points via prompts, retrieved data and memory (source 24).
12. **OWASP Top 10:2025 is final** (A03 Software Supply Chain Failures, A10 Mishandling of Exceptional Conditions; source 15). The audit method now covers supply chain and fail-open error handling. I did not embed the list itself: the pipeline asks for system-specific threats, not category tours.
13. **No Microsoft 365 / Entra knowledge.**
    - Microsoft's app-registration guidance (updated 2026-10-01) ranks credentials: managed identity first, then workload identity federation, then a certificate, and says "Don't use password credentials". It also asks for least-privileged permissions, delegated over app-only, and minimal owners (source 16).
    - Exchange Online RBAC for Applications replaces Application Access Policies for scoping mailbox access (source 17).
    - Consent phishing hardening (source 25).
    - All of this is condensed into one domain note that stresses tenant-wide blast radius.
14. **No children's data or privacy triggers.**
    - Roblox has required age checks for chat since January 2026, so chat is transferred to the platform (source 19).
    - Developers must still honour right-to-erasure requests. Roblox now supports automatic DataStore deletion when entries are keyed by UserId (source 20).
    - PolicyService gates paid random items and external links (source 21).
    - ICO: a DPIA is required for online services offered to children and is embedded in design (source 26).
    - The amended COPPA rule applies, with compliance due 2026-04-22 (source 27).
    - Added as flags for the human, explicitly not legal advice.
15. **Supply chain** (sources 28, 29, 30, 31, 32, 33):
    - The OpenSSF Concise Guide sets dependency selection criteria.
    - Hallucinated package names are a live attack: USENIX Security 2025 found 19.7% of LLM code samples contained one. This matters here because agents write the code.
    - SLSA 1.2 (Build L0–3 and the new Source track) and SBOMs are recommended only when software is distributed or regulation requires it. The EU CRA's reporting duties started 2026-09-11, and its SBOM and other obligations apply from 2027-12-11.
16. **Auditor practice.** Added:
    - attack-surface mapping, source→sink taint review, authorisation matrix, business-logic abuse and configuration review (OWASP Top 10 A01, A02, A10; OWASP API Top 10 2023 for BOLA, BFLA and resource consumption, source 34)
    - dependency reachability
    - SAST as a lead generator with confirmation, including the PSScriptAnalyzer security rules verified in the current rule list (source 35)
    - secret scanning of history, with rotation rather than deletion. Gitleaks is now security-patch-only; its author moved to Betterleaks (source 36). Trufflehog is listed too.
    - fix verification on re-audit
17. **Severity.** CVSS v4 says Base scores "measure the severity of a vulnerability and should not be used alone to assess risk" and should be labelled CVSS-B, BT and so on (source 37). Decision: use the same OWASP likelihood × impact matrix in both agents so the threat model and audit speak one language. Advisory CVSS appears only as a labelled input, adjusted for reachability.
18. **Evidence standard.** Each finding needs source, sink, exploit scenario and confidence. Untraced issues go under "Leads not confirmed", and hardening goes under its own heading with no severity. This keeps false positives out of the FAIL/T-9xx loop.

### Over-engineering or bloat removed or avoided
19. The old prompt implied full STRIDE coverage of everything. Now: skip categories that aren't credible and don't write rows to show coverage. A tier (Light, Standard, High) with rough threat counts sizes the output. "High" means deeper on the top risks, not wider.
20. Old "Attackers" examples could invite nation-state theatre. Now: leave nation-states out unless there's a real reason.

## Changes applied
- `threat-modeler.md`, 41 → 89 lines:
  - The Four Questions method, with a risk-tier step and a technique-selection step (STRIDE per interaction, abuse cases, attack tree, LINDDUN, LLM/agent).
  - A response type for each threat (mitigate, eliminate, transfer, accept) and a validation checklist.
  - The OWASP rating matrix.
  - Domain notes: Roblox, M365/Entra, web APIs, LLM/agents.
  - Output sections added: Scope & tier, Security baseline (ASVS level or MASVS), Privacy & compliance triggers. The threat table gains category, severity and response columns.
  - Stable IDs on re-run, and verification of uncertain claims.
  - The return block is unchanged.
- `security-auditor.md`, 45 → 72 lines:
  - Hard rules: no fix modes, no installs, no live calls, redacted secrets, CodeQL licence.
  - An 11-step method, including re-audit-first and quick-mode scoping.
  - A severity rubric with likelihood evidence rules, and an evidence standard.
  - Output sections added: Scope & method, Secrets report, Leads not confirmed, Hardening, Verified. Findings gain confidence, CWE and fix-proving test fields; the SR table gains a malicious-case-test column.
  - FAIL now explicitly includes `partial` SRs.
  - Stage number corrected. The return block is unchanged.

## Deliberately not added
- **Full ASVS, Top 10 or CWE Top 25 checklists in the prompts.** They are long, go stale, and push the agent toward category tours. The baseline level plus the system-specific SRs carries the value. CWE IDs are optional on findings.
- **CVSS v4 scoring of the auditor's own findings.** It costs effort and gives false precision for a solo developer. CVSS is kept only as labelled advisory input.
- **PASTA, OCTAVE, VAST.** These are organisation-scale methods with no payoff here.
- **NIST SSDF in the prompts.** SSDF is an organisation-level practice framework that the pipeline as a whole already embodies. SP 800-218r1 (SSDF 1.2) is still an initial public draft (Dec 2025) per NIST's own page (sources 38, 39).
- **SLSA levels, SBOM generation or signing by default.** These are only triggered by distribution or regulation.
- **A specific tool install list.** Tools are used only if already present, so the auditor can't mutate the environment.
- **Detailed GDPR or COPPA legal content.** The agent flags triggers; legal judgement belongs to the human.

## Proposals for files I don't own
1. **skills/ship/SKILL.md**:
   - Gate B should also show the threat model's **tier** and **ASVS level**.
   - Quick-mode step 4's trust-boundary list should add "LLM prompts/tools, Entra app registrations or Graph permissions, dependency changes". These are the routes by which the owner's projects most often change risk.
   - The Stage 7 FAIL routing should say "each unenforced or partial SR-xx" to match the auditor.
   - The audit brief should say "re-audit: verify prior SEC-xx first" on cycle 2.
2. **Stage numbering is inconsistent.** Descriptions say docs-writer is "stage 10" and the auditor was "stage 9", but SKILL.md has Docs at Stage 8. Align the docs-writer description (and any others) with SKILL.md.
3. **product-analyst.md**: the non-functional requirements should state **whose personal data is processed** and **the audience age, including whether children are likely**. The threat-modeler's privacy triggers depend on it.
4. **architect.md**: trust boundaries should explicitly include **LLM context**, meaning what untrusted content enters a prompt and which tools the model can call, and **app identities and their permission scopes**, e.g. the Graph permissions an app registration holds.
5. **stacks/powershell.md** (Security):
   - Add the Entra credential order: managed identity, then workload identity federation, then a certificate, and never client secrets (source 16).
   - Add that Exchange Online RBAC for Applications replaces Application Access Policies (source 17), and `Sites.Selected` for SharePoint.
   - Name the PSScriptAnalyzer security rules (source 35).
6. **stacks/luau.md** (Security): add `PolicyService:GetPolicyInfoForPlayerAsync` gating for paid random items and external links (source 21), and keying DataStore entries by UserId so Roblox's automatic right-to-erasure deletion works (source 20).
7. **stacks/typescript.md**: consider pnpm's `minimumReleaseAge` cooldown against fast-yanked malicious versions such as the Shai-Hulud worm. One secondary source says pnpm 11 enables it by default. Not verified against pnpm docs; the stacks owner should confirm.
8. **New stack pack, `ai-agent` or `llm` (via agent-smith).** The owner builds agents, so every agent, not just security, should get binding conventions on LLM use, so that coder and reviewer apply them too. Suggested contents:
   - tool allow-lists and least-privilege credentials
   - human approval for irreversible actions
   - treating output as untrusted
   - no secrets in prompts
   - token, cost and loop caps
   - an eval and injection test approach
   - MCP server vetting
9. **code-reviewer.md**: when a task satisfies an SR, the reviewer should require the malicious-case test that test-engineer is told to write. This closes the loop the auditor now checks.

## Sources
1. https://www.threatmodelingmanifesto.org/
2. https://cheatsheetseries.owasp.org/cheatsheets/Threat_Modeling_Cheat_Sheet.html
3. https://arxiv.org/pdf/2208.01524 (quotes Shostack 2014 p.80 on per-element vs per-interaction)
4. https://learn.microsoft.com/en-us/azure/security/develop/threat-modeling-tool-threats ; https://learn.microsoft.com/en-us/azure/security/develop/threat-modeling-tool
5. https://linddun.org/
6. https://raw.githubusercontent.com/OWASP/ASVS/master/5.0/en/0x03-What-is-the-ASVS.md
7. https://raw.githubusercontent.com/OWASP/ASVS/master/5.0/en/0x17-V8-Authorization.md ; https://github.com/OWASP/ASVS/tree/master/5.0/en
8. https://genai.owasp.org/llm-top-10/
9. https://genai.owasp.org/llmrisk/llm01-prompt-injection/
10. https://genai.owasp.org/llmrisk/llm062025-excessive-agency/
11. https://genai.owasp.org/resource/owasp-top-10-for-agentic-applications-for-2026/
12. https://www.giskard.ai/knowledge/owasp-top-10-for-agentic-application-2026 (secondary; category names)
13. https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/
14. https://community.owasp.org/OWASP_Risk_Rating_Methodology
15. https://top10.owasp.org/2025 ; https://www.theregister.com/2025/11/11/new_owasp_top_ten_broken/
16. https://learn.microsoft.com/en-us/entra/identity-platform/security-best-practices-for-app-registration
17. https://learn.microsoft.com/Exchange/permissions-exo/application-rbac
18. https://create.roblox.com/docs/scripting/security/security-tactics
19. https://about.roblox.com/newsroom/2025/11/roblox-requires-age-checks-limits-minor-and-adult-chat ; https://techcrunch.com/2026/01/07/roblox-now-requires-all-users-globally-to-complete-age-checks-to-access-chat
20. https://create.roblox.com/docs/production/publishing/RTBF-and-creators ; https://create.roblox.com/docs/cloud/webhooks/automate-right-to-erasure
21. https://create.roblox.com/docs/reference/engine/classes/PolicyService
22. https://github.com/github/codeql-cli-binaries/blob/main/LICENSE.md
23. https://mas.owasp.org/MASVS/
24. https://www.microsoft.com/en-us/security/blog/2026/02/03/microsoft-sdl-evolving-security-practices-for-an-ai-powered-world/
25. https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/protect-against-consent-phishing
26. https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/2-data-protection-impact-assessments/
27. https://www.alstonprivacy.com/ftc-publishes-amendments-to-coppa-rule/ (secondary; FTC rule published 2025-04-22, compliance 2026-04-22)
28. https://best.openssf.org/Concise-Guide-for-Evaluating-Open-Source-Software
29. https://labs.cloudsecurityalliance.org/research/csa-research-note-slopsquatting-ai-supply-chain-20260419/ (summarising USENIX Security 2025 "We Have a Package for You!")
30. https://slsa.dev/spec/ ; https://slsa.dev/spec/v1.2/build-track-basics
31. https://www.cisa.gov/sites/default/files/2025-08/2025_CISA_SBOM_Minimum_Elements.pdf
32. https://www.techtarget.com/cybersecurity/feature/EU-Cyber-Resilience-Act-reporting-What-CISOs-need-to-know (CRA dates; secondary)
33. https://docs.github.com/en/code-security/secret-scanning/introduction/about-push-protection
34. https://api-security.owasp.org/editions/2023/en/0x11-t10
35. https://learn.microsoft.com/en-us/powershell/utility-modules/psscriptanalyzer/rules/readme
36. https://github.com/gitleaks/gitleaks (README: feature-complete, security patches only; author moved to Betterleaks)
37. https://www.first.org/cvss/v4.0/user-guide
38. https://csrc.nist.gov/pubs/sp/800/218/r1/ipd
39. https://csrc.nist.gov/projects/ssdf/news
40. https://cwe.mitre.org/top25/archive/2025/2025_cwe_top25.html (2025 list, released 2025-12-15; used for the CWE field example CWE-639)
41. https://thenewstack.io/opengrep-launches-as-free-fork-after-semgrep-license-shift/ (Semgrep rules licence change and the Opengrep fork, hence "semgrep/opengrep")
