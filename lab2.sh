#!/usr/bin/env bash
# ============================================================================
# Checkpoint 2 (CP-2) - Computação em Nuvem - FIAP
# LAB 2 : Imagem Node.js com Dockerfile multi-stage (boas práticas),
#         tagueamento versionado, push para Docker Hub e docker run
#         com volume persistente.
#
# Pré-requisitos (macOS):
#   - Docker Desktop instalado e em execução
#   - Conta no Docker Hub (para o push)
#
# Uso:
#   DOCKERHUB_USER=seulogin ./lab2.sh          # faz tudo (build + push + run)
#   ./lab2.sh build                            # apenas builda
#   ./lab2.sh run                              # executa container
#   ./lab2.sh down                             # remove container e volume
# ============================================================================

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB2_DIR="${BASE_DIR}/lab2-node-multistage"

DOCKERHUB_USER="${DOCKERHUB_USER:-seuusuario}"
IMAGE_NAME="lab-node-multistage"
IMAGE_TAG="1.0.0"
FULL_IMAGE="${DOCKERHUB_USER}/${IMAGE_NAME}:${IMAGE_TAG}"

log()  { printf "\n\033[1;36m[LAB2]\033[0m %s\n" "$*"; }
warn() { printf "\n\033[1;33m[AVISO]\033[0m %s\n" "$*"; }
die()  { printf "\n\033[1;31m[ERRO]\033[0m %s\n" "$*" >&2; exit 1; }

check_docker() {
  command -v docker >/dev/null 2>&1 || die "Docker não encontrado. Instale o Docker Desktop."
  docker info >/dev/null 2>&1 || die "Docker não está em execução. Abra o Docker Desktop."
}

prepare_lab2() {
  log "Preparando arquivos do LAB 2 em ${LAB2_DIR}"
  mkdir -p "${LAB2_DIR}/src"

  cat > "${LAB2_DIR}/package.json" <<'JSON'
{
  "name": "lab-node-multistage",
  "version": "1.0.0",
  "main": "dist/server.js",
  "scripts": {
    "build": "tsc",
    "start": "node dist/server.js"
  },
  "dependencies": {
    "express": "4.21.2"
  },
  "devDependencies": {
    "@types/express": "5.0.1",
    "@types/node": "22.13.10",
    "typescript": "5.8.2"
  }
}
JSON

  cat > "${LAB2_DIR}/tsconfig.json" <<'JSON'
{
  "compilerOptions": {
    "target": "ES2020",
    "module": "CommonJS",
    "rootDir": "src",
    "outDir": "dist",
    "strict": true,
    "esModuleInterop": true
  }
}
JSON

  cat > "${LAB2_DIR}/src/server.ts" <<'TS'
import express from "express";
import fs from "fs";
import os from "os";
import path from "path";

const app  = express();
const port = 3000;
const dataFile = "/data/visits.json";
const startedAt = new Date();

interface Store { count: number; lastVisit?: string; }

function readStore(): Store {
  try { return JSON.parse(fs.readFileSync(dataFile, "utf-8")); }
  catch { return { count: 0 }; }
}
function writeStore(s: Store) {
  fs.mkdirSync(path.dirname(dataFile), { recursive: true });
  fs.writeFileSync(dataFile, JSON.stringify(s));
}

app.get("/api/stats", (_req, res) => {
  const s = readStore();
  s.count = (s.count || 0) + 1;
  s.lastVisit = new Date().toISOString();
  writeStore(s);
  res.json({
    visits:    s.count,
    lastVisit: s.lastVisit,
    hostname:  os.hostname(),
    node:      process.version,
    startedAt: startedAt.toISOString()
  });
});

app.get("/api/reset", (_req, res) => {
  writeStore({ count: 0 });
  res.json({ ok: true });
});

app.get("/", (_req, res) => {
  res.sendFile(path.join(__dirname, "public", "index.html"));
});

app.use(express.static(path.join(__dirname, "public")));

app.listen(port, () => console.log(`Servidor na porta ${port}`));
TS

  mkdir -p "${LAB2_DIR}/src/public"
  cat > "${LAB2_DIR}/src/public/index.html" <<'HTML'
<!doctype html>
<html lang="pt-br">
<head>
  <meta charset="utf-8" />
  <title>Lab Node.js Multi-Stage - FIAP CP2</title>
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      min-height: 100vh;
      background: linear-gradient(135deg, #1a0b2e 0%, #2d1b4e 50%, #ed0c6e 100%);
      display: flex; align-items: center; justify-content: center;
      padding: 24px; color: #fff;
    }
    .card {
      background: rgba(255,255,255,0.08);
      backdrop-filter: blur(20px);
      -webkit-backdrop-filter: blur(20px);
      border: 1px solid rgba(255,255,255,0.15);
      border-radius: 20px;
      padding: 40px 48px;
      max-width: 560px; width: 100%;
      box-shadow: 0 20px 60px rgba(0,0,0,0.4);
    }
    .badge {
      display: inline-block;
      background: rgba(237,12,110,0.25);
      border: 1px solid rgba(237,12,110,0.5);
      color: #ffb3d1;
      padding: 4px 12px;
      border-radius: 999px;
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 1px;
      text-transform: uppercase;
      margin-bottom: 16px;
    }
    h1 {
      font-size: 28px;
      margin-bottom: 8px;
      background: linear-gradient(90deg,#fff 0%,#ffb3d1 100%);
      -webkit-background-clip: text;
      -webkit-text-fill-color: transparent;
    }
    .sub { color: rgba(255,255,255,0.6); font-size: 14px; margin-bottom: 32px; }
    .counter {
      text-align: center;
      padding: 32px 16px;
      background: rgba(0,0,0,0.25);
      border-radius: 14px;
      margin-bottom: 24px;
      border: 1px solid rgba(255,255,255,0.08);
    }
    .counter .label {
      font-size: 12px;
      text-transform: uppercase;
      letter-spacing: 2px;
      color: rgba(255,255,255,0.5);
      margin-bottom: 8px;
    }
    .counter .value {
      font-size: 72px;
      font-weight: 800;
      line-height: 1;
      background: linear-gradient(135deg,#ed0c6e 0%,#ff6b9d 100%);
      -webkit-background-clip: text;
      -webkit-text-fill-color: transparent;
    }
    .info { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; margin-bottom: 24px; }
    .info div {
      background: rgba(0,0,0,0.2);
      padding: 12px 16px;
      border-radius: 10px;
      border: 1px solid rgba(255,255,255,0.06);
    }
    .info .k { font-size: 11px; color: rgba(255,255,255,0.5); text-transform: uppercase; letter-spacing: 1px; }
    .info .v { font-size: 13px; color: #fff; margin-top: 4px; word-break: break-all; font-family: ui-monospace, Menlo, monospace; }
    .actions { display: flex; gap: 12px; }
    button {
      flex: 1;
      padding: 12px 20px;
      border-radius: 10px;
      border: 0;
      font-size: 14px;
      font-weight: 600;
      cursor: pointer;
      transition: transform 0.1s, opacity 0.2s;
    }
    button:hover { transform: translateY(-1px); }
    button:active { transform: translateY(0); }
    .btn-primary { background: linear-gradient(135deg,#ed0c6e,#c20a5b); color: #fff; }
    .btn-ghost { background: rgba(255,255,255,0.08); color: #fff; border: 1px solid rgba(255,255,255,0.15); }
    footer { margin-top: 24px; text-align: center; font-size: 11px; color: rgba(255,255,255,0.4); }
    .dot { display: inline-block; width: 8px; height: 8px; border-radius: 50%; background: #4ade80; margin-right: 6px; box-shadow: 0 0 8px #4ade80; }
  </style>
</head>
<body>
  <div class="card">
    <span class="badge"><span class="dot"></span>Container ativo</span>
    <h1>Lab Node.js Multi-Stage</h1>
    <p class="sub">FIAP · Checkpoint 2 · Computação em Nuvem · LAB 2</p>

    <div class="counter">
      <div class="label">Visitas persistidas no volume</div>
      <div class="value" id="visits">—</div>
    </div>

    <div class="info">
      <div><div class="k">Hostname</div><div class="v" id="hostname">—</div></div>
      <div><div class="k">Node.js</div><div class="v" id="node">—</div></div>
      <div><div class="k">Última visita</div><div class="v" id="last">—</div></div>
      <div><div class="k">Container iniciado</div><div class="v" id="started">—</div></div>
    </div>

    <div class="actions">
      <button class="btn-primary" onclick="carregar()">Incrementar visita</button>
      <button class="btn-ghost" onclick="reset()">Zerar contador</button>
    </div>

    <footer>Imagem multi-stage · Volume Docker persistente em <code>/data</code></footer>
  </div>

<script>
function fmt(iso){ try { return new Date(iso).toLocaleString("pt-BR"); } catch { return iso; } }

async function carregar() {
  const r = await fetch("/api/stats");
  const d = await r.json();
  document.getElementById("visits").textContent   = d.visits;
  document.getElementById("hostname").textContent = d.hostname;
  document.getElementById("node").textContent     = d.node;
  document.getElementById("last").textContent     = fmt(d.lastVisit);
  document.getElementById("started").textContent  = fmt(d.startedAt);
}

async function reset() {
  if (!confirm("Zerar o contador de visitas?")) return;
  await fetch("/api/reset");
  carregar();
}

carregar();
</script>
</body>
</html>
HTML

  cat > "${LAB2_DIR}/.dockerignore" <<'IGN'
node_modules
dist
npm-debug.log
.git
.gitignore
README.md
IGN

  # Dockerfile multi-stage (build + runtime slim, sem devDependencies)
  cat > "${LAB2_DIR}/Dockerfile" <<'DOCKER'
# STAGE 1 - BUILD
FROM node:22 AS build
WORKDIR /app
COPY package.json ./
RUN npm install
COPY tsconfig.json ./
COPY src ./src
RUN npm run build

# STAGE 2 - RUNTIME (imagem enxuta)
FROM node:22-slim AS runtime
WORKDIR /app
ENV NODE_ENV=production
COPY package.json ./
RUN npm install --omit=dev && npm cache clean --force
COPY --from=build /app/dist ./dist
COPY src/public ./dist/public
VOLUME ["/data"]
EXPOSE 3000
CMD ["node", "dist/server.js"]
DOCKER

  log "LAB 2 preparado."
}

build_lab2() {
  log "Build da imagem multi-stage: ${FULL_IMAGE}"
  (cd "${LAB2_DIR}" && docker build \
    -t "${FULL_IMAGE}" \
    -t "${DOCKERHUB_USER}/${IMAGE_NAME}:latest" .)
  log "Imagens criadas:"
  docker images | grep "${IMAGE_NAME}" || true
}

push_lab2() {
  [[ "${DOCKERHUB_USER}" == "seuusuario" ]] && \
    die "Defina DOCKERHUB_USER antes do push. Ex.: DOCKERHUB_USER=meulogin ./lab2.sh push"

  log "Login no Docker Hub (usuário: ${DOCKERHUB_USER})"
  docker login -u "${DOCKERHUB_USER}"

  log "Push da imagem para o Docker Hub"
  docker push "${FULL_IMAGE}"
  docker push "${DOCKERHUB_USER}/${IMAGE_NAME}:latest"
  log "Imagem publicada: https://hub.docker.com/r/${DOCKERHUB_USER}/${IMAGE_NAME}"
}

run_lab2() {
  log "Executando container (volume persistente em lab2-data)"
  docker rm -f lab-node-multistage >/dev/null 2>&1 || true
  docker volume create lab2-data >/dev/null
  docker run -d \
    --name lab-node-multistage \
    --restart unless-stopped \
    --stop-timeout 15 \
    --cpus="0.5" \
    --memory="256m" \
    -p 3000:3000 \
    -v lab2-data:/data \
    "${FULL_IMAGE}"

  sleep 3
  log "Validando aplicação em http://localhost:3000"
  curl -fsS http://localhost:3000 || warn "App ainda não respondeu."
  echo
  curl -fsS http://localhost:3000 || true
  echo
  log "Container em execução:"
  docker ps --filter name=lab-node-multistage
}

down_lab2() {
  log "Removendo container e volume do LAB 2"
  docker rm -f lab-node-multistage >/dev/null 2>&1 || true
  docker volume rm lab2-data     >/dev/null 2>&1 || true
}

usage() {
  cat <<USAGE
Uso: ./lab2.sh <comando>

Comandos:
  all       Prepara, builda, faz push e roda o LAB 2 (default)
  prepare   Apenas gera arquivos (Dockerfile, package.json, código)
  build     Builda a imagem multi-stage
  push      Login e push da imagem no Docker Hub
  run       Executa o container com docker run + volume persistente
  down      Remove container e volume do LAB 2
  status    Mostra container e imagem

Variáveis:
  DOCKERHUB_USER   Usuário do Docker Hub (obrigatório para o push).
                   Ex.: DOCKERHUB_USER=meulogin ./lab2.sh
USAGE
}

main() {
  check_docker
  local cmd="${1:-all}"
  case "${cmd}" in
    all)     prepare_lab2; build_lab2; push_lab2; run_lab2 ;;
    prepare) prepare_lab2 ;;
    build)   prepare_lab2; build_lab2 ;;
    push)    push_lab2 ;;
    run)     run_lab2 ;;
    down)    down_lab2 ;;
    status)
      docker ps --filter name=lab-node-multistage || true
      docker images | grep "${IMAGE_NAME}" || true
      ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
  log "Concluído."
}

main "$@"
