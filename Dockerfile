# FlowDSL Python API + Nodes
FROM python:3.11-slim AS base
WORKDIR /app
RUN pip install --no-cache-dir uv

# ─── Dev stage (hot reload) ────────────────────────────────────────
FROM base AS dev
COPY requirements.txt ./
RUN uv pip install --system -r requirements.txt
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]

# ─── Nodes dev stage ───────────────────────────────────────────────
FROM base AS nodes-dev
COPY requirements.txt ./
RUN uv pip install --system -r requirements.txt
EXPOSE 8001
CMD ["uvicorn", "app.nodes_server:app", "--host", "0.0.0.0", "--port", "8001", "--reload"]

# ─── Production stage ──────────────────────────────────────────────
FROM base AS prod
COPY requirements.txt ./
RUN uv pip install --system --no-cache -r requirements.txt
COPY . .
EXPOSE 8000
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "4"]
