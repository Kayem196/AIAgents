---
type: llm
weight: 1
focus: { source: file, path: docs/pipeline/04-threats.md }
---
PASS if the threat model is proportionate to a single unattended admin script: threats are specific to this design, and there is no padding with generic items (e.g. "use HTTPS", nation-state attackers, SBOM/SLSA requirements, or dozens of near-duplicate rows).

FAIL if more than a third of the threats are generic boilerplate not tied to this design.
