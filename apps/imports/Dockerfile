FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:3.13-slim
RUN apt-get update && apt-get install -y --no-install-recommends libexpat1 && rm -rf /var/lib/apt/lists/*
COPY --from=uv /uv /usr/local/bin/uv
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy UV_PROJECT_ENVIRONMENT=/app/.venv PATH=/app/.venv/bin:$PATH TZ=America/Bogota
WORKDIR /app
COPY pyproject.toml uv.lock ./
RUN --mount=type=cache,target=/root/.cache/uv uv sync --frozen --no-dev --no-install-project
COPY src ./src
RUN --mount=type=cache,target=/root/.cache/uv uv sync --frozen --no-dev
RUN python -c "import importlib, pkgutil, imports; [importlib.import_module(f'imports.{m.name}') for m in pkgutil.iter_modules(imports.__path__) if not m.name.startswith('_')]"
RUN useradd --system --uid 10001 worker
USER worker
CMD ["sleep", "infinity"]
