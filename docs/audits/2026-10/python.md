# Audit: stacks/python.md (verified 2026-10-06)

## Verdict (before)
**Sound but thin and partly stale.** It got the fundamentals right: uv, Ruff, src layout, Pydantic at boundaries, list-form subprocess, safe_load, trusted publishing. But it gave no proportionality guidance (script vs CLI vs library vs service), missed PEP 723 scripts entirely (the most relevant shape for an IT admin), and had several outdated or underspecified recommendations. 60 lines; now 179, within the 230 budget.

## Findings

### Wrong
| Finding | Source |
|---|---|
| "Relying on dict or set ordering from external data" is a muddled pitfall. Dicts have been insertion-ordered since 3.7; only set order is undefined. Replaced with a precise set-ordering pitfall. | Language reference (dict ordering since 3.7) |
| Release said "pinned deps from the lockfile" for Docker but gave no mechanism. A naive single-stage `pip install` contradicts Astral's guidance. | https://docs.astral.sh/uv/guides/integration/docker/ · https://github.com/astral-sh/uv-docker-example |

### Outdated
| Finding | Source |
|---|---|
| "Python 3.12+". 3.12 is now security-only. 3.14 is the current bugfix release, 3.15.0 is due 2026-10-09, and 3.10 went EOL on 2026-10. | https://devguide.python.org/versions/ · https://peps.python.org/pep-0790/ · https://www.python.org/downloads/ |
| "mypy or pyright in strict" ignored the 2026 landscape. Pyrefly reached a stable 1.0 on 2026-05-12. ty is still 0.0.x beta. mypy is at 2.4 with the lowest conformance (~71% vs pyright ~89%, ty ~88%, pyrefly ~94%). | https://github.com/facebook/pyrefly/releases/tag/1.0.0 · https://github.com/python/typing/tree/main/conformance · https://mypy-lang.blogspot.com/ · https://docs.astral.sh/ty/ |
| httpx was recommended as the default HTTP client. **httpx has not released since 0.28.1 (Dec 2024)**. Pydantic now maintains `httpx2` as the continuation, and Starlette's TestClient supports it. requests is actively maintained (2.34.2, May 2026). | https://pypi.org/project/httpx/ · https://pypi.org/project/httpx2/ · https://github.com/pydantic/httpx2 · https://pypi.org/project/requests/ · https://github.com/Kludex/starlette/releases |
| The Ruff guidance implied a minimal config. **Ruff 0.16 (2026-07-23) enables ~413 rules by default**, including B, UP, I, ASYNC and DTZ, but only S102/S110/S112 from bandit. Old `select = [...]` lists now *reduce* coverage, and the Ruff version must be pinned. | https://astral.sh/blog/ruff-v0.16.0 · https://docs.astral.sh/ruff/default-rules/ |
| `pip-audit` was the only scanner listed. It is still valid and reads `pylock.toml`. `uv audit` (preview, OSV-based) and an opt-in malware check now exist, and `exclude-newer` accepts relative cool-down durations. | https://github.com/pypa/pip-audit · https://astral.sh/blog/uv-audit · https://docs.astral.sh/uv/reference/settings/ |
| pytest config was not mentioned. pytest 9 has a native `[tool.pytest]` table and `strict = true`. | https://docs.pytest.org/en/stable/changelog.html |

### Missing
| Finding | Source |
|---|---|
| PEP 723 single-file scripts (`uv init/add/lock --script`, `uv run`) and a decision table for the project shape (script / CLI / library / service), with promotion triggers. | https://docs.astral.sh/uv/guides/scripts/ · https://docs.astral.sh/uv/concepts/projects/init/ |
| PEP 735 `[dependency-groups]` vs extras; the PEP 751 `pylock.toml` export and its tool support (pip still experimental). | https://packaging.python.org/en/latest/specifications/dependency-groups/ · https://docs.astral.sh/uv/concepts/projects/export/ |
| Build backend choice: `uv_build` is pure-Python only, with an upper bound; hatchling, setuptools and maturin cover the other cases. | https://docs.astral.sh/uv/concepts/build-backend/ |
| PEP 740 attestations. `pypa/gh-action-pypi-publish` generates them; `uv publish` only uploads existing ones. PEP 639 SPDX license. | https://docs.pypi.org/attestations/producing-attestations/ · https://docs.astral.sh/uv/guides/package/ · https://packaging.python.org/en/latest/guides/writing-pyproject-toml/ |
| Free-threading and JIT status, so agents don't chase them: free-threading is officially supported but opt-in with a 1–8% single-thread cost; the JIT is experimental. | https://docs.python.org/3/howto/free-threading-python.html · https://www.python.org/downloads/release/python-3140/ |
| FastAPI `def` vs `async def`, workers vs replicas, and FastAPI 0.142's native OpenTelemetry. OTel Python logs are still in development. | https://fastapi.tiangolo.com/async/ · https://fastapi.tiangolo.com/deployment/server-workers/ · https://fastapi.tiangolo.com/advanced/opentelemetry/ · https://opentelemetry.io/docs/languages/python/ |
| Security gaps: tarfile `filter="data"` (default only from 3.14), zip bombs, the XML/Expat status, SSRF, `secrets`/`compare_digest`, `keyring` for admin CLIs, managed identity over secrets, Ruff `S` replacing Bandit, OWASP Top 10:2025 (A03 supply chain, A10 exceptional conditions). | https://docs.python.org/3/library/tarfile.html#extraction-filters · https://docs.python.org/3/library/xml.html · https://docs.python.org/3/library/security_warnings.html · https://top10.owasp.org/2025 · https://cheatsheetseries.owasp.org/cheatsheets/Deserialization_Cheat_Sheet.html · https://docs.astral.sh/ruff/rules/ |
| Distribution to non-Python users: PyInstaller one-folder vs one-file trade-offs, no cross-compiling, code signing. Nuitka and PyApp as alternatives. | https://pyinstaller.org/en/stable/operating-mode.html · https://nuitka.net/ · https://github.com/ofek/pyapp |
| Windows: the Python install manager is now recommended; the classic installer is deprecated in 3.14 and won't exist for 3.16+. 3.15 makes UTF-8 the default encoding (PEP 686), so `encoding=` matters until then. | https://docs.python.org/3/using/windows.html · https://docs.python.org/3.15/whatsnew/3.15.html |
| Hypothesis: when it's worth it. Coverage: branch coverage and a floor, not 100%. | https://hypothesis.readthedocs.io/ · https://coverage.readthedocs.io/ |

### Over-engineered / bloat
The old pack was small, with no real bloat. In the rewrite I deliberately scoped heavy items to **services only** or made them **optional**: OTel, the malware check, cool-downs, CI type gates for scripts, and the Hypothesis criteria.

## Changes applied
I rewrote `stacks/python.md` and kept every heading: Detect, Project layout, Tooling, Conventions, Testing, Security, Release, Common pitfalls, plus a new References section.

Key additions:
- The shape decision table and promotion rule.
- A baseline `pyproject.toml` with dependency groups, `uv_build`, native pytest config with registered markers, Ruff `S`, and pyright strict.
- A type-checker decision: pyright by default, pyrefly as a stable alternative, mypy when you need its plugins, ty kept out of CI.
- HTTP client guidance (requests for sync; httpx2 or aiohttp in an ADR for async) and the FastAPI async/workers rules.
- The Astral Docker recipe and the trusted-publishing and attestations flow.
- A Windows `.cmd` launcher for PEP 723 scripts, matching the owner's .ps1 + .cmd preference.
- Proportionality notes for scripts vs services throughout.

## Deliberately NOT added
| Item | Why not |
|---|---|
| t-strings (PEP 750) for safe SQL/HTML | Library support is still immature; revisit next audit. |
| Lazy imports (PEP 810), `frozendict`, `sentinel` | 3.15-only; projects target 3.14 until dependencies catch up. |
| Bandit, Safety, Semgrep | Ruff `S` covers Bandit's checks. Semgrep belongs to the security-auditor's discretion, not the stack baseline. |
| Free-threaded tuning, the JIT, mypyc, Cython | Irrelevant for typical projects. |
| SBOM generation (CycloneDX) | Only needed when a customer or regulation requires it; the threat-modeler can raise it. |
| pre-commit hooks, tox/nox | CI plus `uv run` is enough. nox is only worth it for libraries testing a version matrix, and the architect can add it. |
| Docker Hardened Images / distroless specifics | "Pin the base by digest" plus a slim base is the proportionate default. |
| Astral joining OpenAI (announced 2026-03-19) | Not actionable. The tools are MIT/Apache-licensed and uv.lock exports to the PEP 751 standard, so lock-in is low. Noted here for awareness only. |
| Microsoft Graph / MSAL specifics | They belong in the PowerShell/M365 context or an architecture ADR. The pack only says to prefer managed identity and certificates over secrets. |

## Proposals for files I don't own
1. **architect.md**: when `stack.md` lists several options (type checker, HTTP client, web framework), require an ADR naming the choice. The Python pack now depends on this ("choose one, record in an ADR").
2. **ship/SKILL.md (Stage 0 Intake)**: ask the "shape" question (script / CLI / library / service) or derive it, and record it in `00-brief.md`. Packs can then key their proportionality off it. No contract change is needed; it's just one more intake answer.
3. **typescript.md** (and any pack recommending a client library): consider the same "verify the maintenance status of key libraries" note. The httpx stall shows that popular ≠ maintained.
4. **security-auditor.md / threat-modeler.md**: reference OWASP Top 10:**2025** IDs (A03 supply chain, A10 exceptional conditions are new) if they cite 2021 IDs.
5. **coder.md**: step 3 runs "the stack's linter or formatter". Consider adding "and type checker if stack.md defines a CI gate", since the Python pack now gates on one.
