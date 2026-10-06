# Stack pack: Python

## Detect
`pyproject.toml`, `uv.lock`, `pylock.toml`, `requirements*.txt`, `setup.py`/`setup.cfg`, `*.py`. A `.py` file starting with a `# /// script` block is a PEP 723 single-file script. An existing project on Poetry, PDM or pip-tools keeps its tool; migrating to uv is a separate task the human must ask for.

## Project layout
**Pick the smallest shape that fits, and promote it when it outgrows that shape.** The architect records the choice.

| Shape | Use when | Start with |
|---|---|---|
| Single-file script (PEP 723) | One file, a few deps, run by you or a few colleagues: admin automation, reports, one-off jobs | `uv init --script tool.py`; deps live inline in the file |
| CLI app | Several modules, needs real tests, or other people install it | `uv init --package`: src layout plus a `[project.scripts]` entry point |
| Library | Other code imports it | `uv init --lib`: src layout, `py.typed`, deliberate public API in `__init__.py`, semver |
| Service (API or worker) | Long-running and networked | `uv init --package` plus a settings module, health endpoint and Dockerfile |

Promote a script to a package when it gains a second file, passes roughly 300–500 lines, needs more than smoke tests, or others need versioned updates. Don't build a library-style public API for an app.

```
src/<package>/
  __init__.py
  __main__.py          CLI: `python -m <package>` calls cli.main()
  cli.py | api.py      thin edge: parse input, call core, format output
  core/ ...            pure logic, no I/O
  settings.py          the only place that reads the environment
tests/
  conftest.py
  test_<module>.py
pyproject.toml         single source of truth: metadata, deps, tool config
uv.lock                committed
.python-version        `uv python pin 3.14`
.env.example           documents env vars with placeholders; real .env is gitignored
```
The **src layout** stops tests from importing the working copy instead of the installed package.

Baseline `pyproject.toml` (trim for scripts, which carry their metadata inline):
```toml
[project]                         # name/version/dependencies come from `uv init` / `uv add`
requires-python = ">=3.14"        # app: the version you deploy. Library: oldest version CI tests (>=3.11 today). Never an upper bound.
[project.scripts]
mytool = "mytool.cli:main"
[dependency-groups]               # PEP 735: dev-only and not published. uv syncs `dev` by default.
dev = ["pytest>=9", "pytest-cov", "ruff~=0.16.0", "pyright[nodejs]"]
[build-system]
requires = ["uv_build>=0.12,<0.13"]
build-backend = "uv_build"
[tool.pytest]                     # pytest 9 native TOML table
testpaths = ["tests"]
strict = true                     # strict config, markers, xfail and parametrize ids
addopts = ["-m", "not integration"]
markers = ["integration: needs real external services"]
[tool.coverage.run]
branch = true
[tool.ruff.lint]
extend-select = ["S"]             # add when the code touches untrusted input, subprocess or network
[tool.ruff.lint.per-file-ignores]
"tests/**" = ["S101"]
[tool.pyright]
typeCheckingMode = "strict"       # "standard" when adopting an existing untyped codebase
```

## Tooling
- **Python**: new apps target **3.14**, the current bugfix release. 3.11–3.13 get security fixes only, and 3.10 and older are end-of-life. **3.15.0 is due 2026-10-09**: adopt it once your key dependencies ship wheels for it, not on day one. Libraries support every non-EOL version they test in CI.
- **Free-threaded build (3.14t) and JIT: ignore them by default.** Free-threading is officially supported but opt-in. It costs about 1–8% single-thread speed, and some C extensions re-enable the GIL. Consider it only for measured CPU-bound, thread-parallel work. The JIT is still experimental and is never a reason to choose a version.
- **uv** handles Python installs, environments, locking, running, building and publishing: `uv sync --locked`, `uv run`, `uv add`, `uv add --dev`, `uv lock --upgrade-package <name>`. uv is pre-1.0 (0.12.x) and changes quickly, so pin it in CI (`astral-sh/setup-uv` with an explicit version) and in Docker.
- **Dependencies**: runtime deps go in `[project.dependencies]` with lower bounds only; the lockfile does the pinning. Optional user-facing features go in extras (`[project.optional-dependencies]`). Test and lint tools go in `[dependency-groups]`, never extras.
- **Lockfile**: commit `uv.lock`. It is cross-platform and includes hashes. Export to the standard **`pylock.toml`** (PEP 751, `uv export -o pylock.toml`) only when a consumer needs the standard format. pip's pylock support is still experimental. Use `requirements.txt` (`uv export --format requirements-txt`, hashes included) only for legacy deploy targets.
- **Build backend**: `uv_build`, the uv default, for pure Python, with an upper bound. Use hatchling when you need build hooks or an unusual layout, setuptools for C extensions, and maturin for Rust.
- **Ruff** for lint and format: `uv run ruff check --fix` then `uv run ruff format`; in CI, `ruff check` and `ruff format --check`. **Ruff 0.16 (July 2026) enables about 400 rules by default**, including bugbear, pyupgrade, isort, async and datetime checks. Start from those defaults rather than an old `select` list. Only 3 bandit rules (S102, S110, S112) are on by default; enable the rest of `S` when the code touches untrusted input, subprocess or network. Add `ANN`/`D` only for a library's public API. Pin Ruff to a minor version (`~=0.16.0`), because new default rules arrive in minor releases.
- **Type checker**: choose **one**, record it in an ADR and gate CI on it.
  - **pyright** (default): the most mature choice, and the same engine as VS Code's Pylance, so the editor and CI agree. Install as `pyright[nodejs]` so Node comes from a wheel.
  - **pyrefly** (Meta, stable since 1.0 in May 2026): much faster, needs no Node, and its typing-spec conformance is on par with ty and above pyright and mypy. A good fit for large codebases. It is younger, so check that it supports your frameworks.
  - **mypy** (2.x): use it when the codebase already does, or when you depend on mypy plugins (e.g. django-stubs). It has the lowest spec conformance of the four.
  - **ty** (Astral): still beta (0.0.x). Fine as an editor language server, but don't gate CI on it yet.
  - Scripts: type hints, yes; a CI type gate is optional.
- **pytest 9** plus **coverage.py** (via `pytest-cov`).

## Conventions
- Type hints on all public functions, written in modern syntax (`X | None`, `list[str]`). Don't let `Any` leak across module boundaries.
- **Data**: frozen or slotted `dataclasses` inside the app. **Pydantic v2** at trust boundaries (API bodies, config, files, third-party API responses), using `Model.model_validate(...)` and `extra="forbid"` on inbound models. Don't convert every internal type to Pydantic; it costs speed and couples your core to the library.
- **Config**: one settings module (`pydantic-settings`, or a small dataclass reading `os.environ` for scripts), validated once at startup so a bad config fails fast. Hold secrets as `SecretStr`. No `os.environ[...]` scattered through the code.
- `pathlib` for paths. Pass `encoding="utf-8"` explicitly when opening text files; Windows defaults to the ANSI code page until 3.15.
- **Logging**: `log = logging.getLogger(__name__)` per module, configured once at the entry point. Libraries never configure logging. Services log JSON to stdout (stdlib plus a JSON formatter, or structlog) with a request or correlation ID. CLIs send human-readable logs to stderr and results to stdout so the output can be piped.
- **CLIs**: `argparse` for scripts and simple tools (no dependencies); **Typer** for multi-command CLIs. Exit with code 0 on success and non-zero on failure. Anything that changes state, such as accounts, files or tenants, gets `--dry-run`/`--what-if` and logs what it changed.
- **HTTP client**: always set explicit timeouts and reuse one `Session`/`Client`.
  - Sync scripts and CLIs: **requests**. It is actively maintained and the simplest option.
  - Async or HTTP/2: the httpx API. **httpx has had no release since 0.28.1 (Dec 2024).** Pydantic now maintains a continuation, **`httpx2`** (same API, `import httpx2`; Starlette's TestClient supports it). For new async code, choose httpx2 or aiohttp in an ADR. Existing httpx code works and needs no urgent migration.
- **Web APIs**: **FastAPI** by default (Pydantic v2, OpenAPI, dependency injection for auth). Use Django (with Ninja or DRF) when you need its batteries: ORM, migrations, admin, auth. Use Litestar if the architect prefers it. Use Flask only for a tiny sync app. Serve with `fastapi run` (uvicorn): one process per container with replicas for scale, or `--workers N` on a plain VM.
- **Async**: only where I/O concurrency pays off (services, many concurrent outbound calls). Scripts and CLIs stay sync and use `concurrent.futures.ThreadPoolExecutor` for parallel I/O.
  - FastAPI: use plain `def` endpoints when they call blocking libraries (FastAPI runs them in a threadpool), and `async def` only when everything they await is async.
  - Use `asyncio.TaskGroup` and `asyncio.timeout()`. Never create a task without keeping a reference to it.
- **Observability (services only)**: FastAPI 0.142+ has native OpenTelemetry when installed with `fastapi[standard]`. Setting `OTEL_EXPORTER_OTLP_ENDPOINT` and `OTEL_SERVICE_NAME` exports request traces, metrics and logs. OTel Python traces and metrics are stable; logs are still in development. Add custom spans only around meaningful work. Scripts and CLIs don't need OTel.
- Keep I/O at the edges and logic pure in the middle; that is what makes the core cheap to test.

## Testing
- `uv run pytest`. Tests live in `tests/`, mirroring the package, with one `test_<module>.py` per module. Use `tmp_path` for files and `monkeypatch` for env vars, and share fixtures through `conftest.py`.
- **Mock at the HTTP boundary, not your own modules**: `responses` (requests), `respx` (httpx), or the client's built-in `MockTransport`. For time, inject a clock or use `time-machine`/`freezegun`.
- FastAPI: `TestClient` plus `app.dependency_overrides` to swap auth and data sources. Run database tests against the real engine (e.g. a container) and mark them `integration`. With `strict = true`, every marker must be registered.
- Async tests: the AnyIO pytest plugin (AnyIO already ships with FastAPI and httpx) or pytest-asyncio. Pick one per project.
- **Coverage**: branch coverage with a `fail_under` floor that stops regressions. Don't chase 100%. Scripts only need tests for their pure functions plus a `--dry-run` smoke run.
- **Hypothesis (property-based testing)** pays off for parsers, serialisers (round-trip properties), validators, and date or money arithmetic: anything with a statable invariant. It's not worth it for glue code or CRUD.

## Security
- **Command injection**: `subprocess.run([...], check=True)` with a list of arguments, never `shell=True`. Resolve executables with `shutil.which` or an absolute path (partial paths can be hijacked through PATH). Calling PowerShell: `["pwsh", "-NoProfile", "-NonInteractive", "-File", script, *args]`.
- **SQL and template injection**: parameterised queries or an ORM. No f-strings in SQL, including inside SQLAlchemy `text()`. Keep Jinja2 autoescape on (`select_autoescape()`).
- **Deserialisation**: never call `pickle`, `shelve`, `marshal` or `jsonpickle` on untrusted data. Use `yaml.safe_load`, never `yaml.load`. Exchange data as JSON validated by Pydantic.
- **Archives**: call `tarfile.extractall(..., filter="data")` explicitly; it only became the default in 3.14. For zip files, check member paths and total uncompressed size before extracting (zip bombs).
- **XML**: a current CPython with Expat ≥ 2.7.2 mitigates entity-expansion attacks. Never enable DTD or external-entity resolution, and cap the size of compressed input.
- **Paths**: for user-supplied paths, `p = (base / name).resolve()`, then require `p.is_relative_to(base.resolve())`.
- **SSRF**: if the server fetches URLs supplied by users, allow-list schemes and hosts, block private and link-local ranges, and don't follow redirects blindly.
- **Secrets**:
  - Keep them in env vars or a secrets manager, out of code and logs. `.env` is gitignored and `.env.example` is committed with placeholders.
  - Desktop and admin CLIs: use `keyring` (Windows Credential Manager) rather than plaintext files.
  - Cloud: prefer managed identity or OIDC workload identity federation, then certificates, then client secrets.
  - Generate tokens with `secrets`, never `random`, and compare them with `hmac.compare_digest`.
- **HTTP**: explicit timeouts, TLS verification always on (never `verify=False`), and verify webhook signatures over the raw body.
- **Web apps**:
  - Authenticate and authorise every route, with FastAPI dependencies applied at router level.
  - Check object-level ownership (IDOR) on every resource access.
  - Restrict CORS to an allow-list.
  - Rate-limit auth and expensive endpoints, and limit request body size.
  - Return generic error bodies: no tracebacks, no `debug=True` in production.
- **Static checks**: Ruff `S` rules (Bandit's checks, so Bandit itself isn't needed). A `# noqa: S603`-style suppression needs a reason comment on the same line.
- **Supply chain** (OWASP A03:2025):
  - Commit `uv.lock`. CI installs with `uv sync --locked`, so the lock is verified and hash-checked.
  - Scan for vulnerabilities in CI with `pip-audit` (stable, PyPA; reads `pylock.toml`) or `uv audit` (faster, OSV-based, still preview).
  - Services and shared libraries fail the build on findings. Personal tools scan before each release.
  - Check a package's exact name, maintainers and history before `uv add`; typosquats are common.
  - Pin GitHub Actions to commit SHAs and grant least-privilege `permissions:`.
  - Production services can optionally add uv's experimental malware check (`[tool.uv.audit] malware-check = true`) and a dependency cool-down (`[tool.uv] exclude-newer = "7 days"`).

## Release
- **Script**: commit `tool.py` (plus `tool.py.lock` from `uv lock --script` when reproducibility matters). Anyone with uv runs it with `uv run tool.py`, and uv fetches the right Python. On Windows, ship a double-clickable launcher `tool.cmd` containing `@uv run --script "%~dp0tool.py" %*`.
- **CLI for Python-capable users**: build a wheel. Users install it in isolation with `uv tool install <package | git URL>`.
- **CLI for non-Python users (e.g. Windows desktops)**:
  - Use **PyInstaller in one-folder mode**, zipped. One-file mode starts slower (it extracts to temp on every run), leaves temp folders behind after crashes, and is harder to debug.
  - Build on each target OS in CI; PyInstaller can't cross-compile.
  - **Code-sign** the executables; unsigned bundles often trip antivirus and SmartScreen.
  - Alternatives: Nuitka (compiles to C, giving a faster and smaller binary in exchange for slow builds; has a commercial tier) or PyApp (a small bootstrapper that installs Python on first run and needs network access).
- **Library**:
  - Build with `uv build` (sdist + wheel), then smoke-test the wheel in a clean environment: `uv run --with dist/<wheel> --no-project -- python -c "import <pkg>"`.
  - Publish from CI with **trusted publishing**: `pypa/gh-action-pypi-publish` in a protected GitHub environment, with `id-token: write` on that job only. It generates **PEP 740 attestations** automatically. `uv publish` uploads attestations but doesn't create them.
  - Declare `license` as an SPDX expression (PEP 639).
- **Service** (Docker, following Astral's uv guide):
  - Multi-stage. The builder stage is `FROM python:3.14-slim` with `COPY --from=ghcr.io/astral-sh/uv:<pinned> /uv /uvx /bin/`.
  - Builder env: `UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_NO_DEV=1 UV_PYTHON_DOWNLOADS=0`.
  - Install dependencies in their own layer with a cache mount (`uv sync --locked --no-install-project`), then copy the source and run `uv sync --locked --no-editable`.
  - The final stage uses the **same Python base image** (the venv points at its interpreter). Copy only `/app/.venv`, run as a non-root user, and set `PYTHONUNBUFFERED=1`.
  - `.dockerignore` excludes `.venv`, `.env` and `.git`.
  - Pin the base image by digest for production, and expose a health endpoint.
- **Python on Windows target machines**: either uv-managed Python or the python.org **Python install manager** (`py`, deployable via MSIX or winget). The classic `.exe` installer is being phased out (PEP 773: no longer built from 3.16), so prefer the install manager for new setups.
- **Versioning**: `uv version --bump patch|minor|major`, update CHANGELOG, tag the release.

## Common pitfalls
- Mutable default arguments (`def f(x=[])`).
- Naive datetimes. `datetime.utcnow()` is deprecated; use `datetime.now(UTC)` and store UTC.
- Blocking calls (`requests`, `time.sleep`, sync DB drivers) inside `async def` stall the whole event loop.
- Swallowed errors (`except:` or `except Exception: pass`). Catch specific exceptions, log with `log.exception(...)`, and fail closed (OWASP A10:2025).
- `assert` used for runtime validation; `python -O` strips it.
- Import-time side effects (network calls, reading settings at import), which break tests and slow CLI startup.
- `pip install` into the system Python, or mixing pip with uv in a uv project. Use `uv add`.
- Text I/O without `encoding="utf-8"` (and the `csv` module without `newline=""`): mojibake in Windows admin scripts.
- Floats for money. Use `decimal.Decimal`.
- Depending on `set` iteration order in output or tests.
- Naming a module after a stdlib one (`logging.py`, `email.py`, `secrets.py`), which shadows it.

## References
Last verified 2026-10. Re-check these when updating the pack.
- Python versions and EOL: https://devguide.python.org/versions/ · 3.15 schedule: https://peps.python.org/pep-0790/ · What's new in 3.15: https://docs.python.org/3.15/whatsnew/3.15.html
- Free-threading: https://docs.python.org/3/howto/free-threading-python.html · Windows install manager: https://docs.python.org/3/using/windows.html
- pyproject guide: https://packaging.python.org/en/latest/guides/writing-pyproject-toml/ · Dependency groups: https://packaging.python.org/en/latest/specifications/dependency-groups/
- uv: https://docs.astral.sh/uv/ (project init, build backend, scripts, export/pylock, Docker, publishing, settings) · releases: https://github.com/astral-sh/uv/releases · uv audit: https://astral.sh/blog/uv-audit
- Ruff 0.16: https://astral.sh/blog/ruff-v0.16.0 · default rules: https://docs.astral.sh/ruff/default-rules/
- Type checkers: typing conformance results: https://github.com/python/typing/tree/main/conformance · pyrefly 1.0: https://github.com/facebook/pyrefly/releases/tag/1.0.0 · mypy: https://mypy-lang.blogspot.com/ · ty: https://docs.astral.sh/ty/ · pyright: https://pypi.org/project/pyright/
- pytest: https://docs.pytest.org/en/stable/changelog.html · coverage.py: https://coverage.readthedocs.io/ · Hypothesis: https://hypothesis.readthedocs.io/
- FastAPI async: https://fastapi.tiangolo.com/async/ · OpenTelemetry: https://fastapi.tiangolo.com/advanced/opentelemetry/ · workers: https://fastapi.tiangolo.com/deployment/server-workers/ · OTel Python: https://opentelemetry.io/docs/languages/python/
- HTTP clients: https://pypi.org/project/httpx/ · https://github.com/pydantic/httpx2 · https://pypi.org/project/requests/
- PyPI trusted publishing and attestations: https://docs.pypi.org/trusted-publishers/ · https://docs.pypi.org/attestations/producing-attestations/ · pip-audit: https://github.com/pypa/pip-audit
- OWASP Top 10:2025: https://top10.owasp.org/2025 · Deserialization cheat sheet: https://cheatsheetseries.owasp.org/cheatsheets/Deserialization_Cheat_Sheet.html · Python security notes: https://docs.python.org/3/library/security_warnings.html · tarfile filters: https://docs.python.org/3/library/tarfile.html#extraction-filters
- PyInstaller: https://pyinstaller.org/en/stable/operating-mode.html · PyApp: https://github.com/ofek/pyapp · Nuitka: https://nuitka.net/
