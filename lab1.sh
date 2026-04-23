#!/usr/bin/env bash
# ============================================================================
# Checkpoint 2 (CP-2) - Computação em Nuvem - FIAP
# LAB 1 : Stack com múltiplos services via docker compose
#         (MySQL + API Node.js + Nginx), rede dedicada, volume persistente,
#         limites de CPU/Memória, restart policy e stop_grace_period.
#
# Pré-requisitos (macOS):
#   - Docker Desktop instalado e em execução
# ============================================================================

set -euo pipefail

BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB1_DIR="${BASE_DIR}/lab1-stack-agenda"

log()  { printf "\n\033[1;36m[LAB1]\033[0m %s\n" "$*"; }
warn() { printf "\n\033[1;33m[AVISO]\033[0m %s\n" "$*"; }
die()  { printf "\n\033[1;31m[ERRO]\033[0m %s\n" "$*" >&2; exit 1; }

check_docker() {
  command -v docker >/dev/null 2>&1 || die "Docker não encontrado. Instale o Docker Desktop."
  docker info >/dev/null 2>&1 || die "Docker não está em execução. Abra o Docker Desktop."
}

prepare_lab1() {
  log "Preparando arquivos do LAB 1 em ${LAB1_DIR}"
  mkdir -p "${LAB1_DIR}/api/src" "${LAB1_DIR}/db/init" "${LAB1_DIR}/nginx"

  # -------- API Node.js (Express + mysql2) --------
  cat > "${LAB1_DIR}/api/package.json" <<'JSON'
{
  "name": "lab-agenda-api",
  "version": "1.0.0",
  "main": "src/server.js",
  "scripts": { "start": "node src/server.js" },
  "dependencies": {
    "express": "4.21.2",
    "mysql2": "3.11.5"
  }
}
JSON

  cat > "${LAB1_DIR}/api/src/server.js" <<'JS'
const express = require("express");
const path    = require("path");
const mysql   = require("mysql2/promise");

const app  = express();
app.use(express.json());
app.use(express.urlencoded({ extended: true }));
app.use(express.static(path.join(__dirname, "public")));

const pool = mysql.createPool({
  host:     process.env.DB_HOST     || "mysql-agenda",
  port:     process.env.DB_PORT     || 3306,
  user:     process.env.DB_USER     || "agenda",
  password: process.env.DB_PASSWORD || "agenda123",
  database: process.env.DB_NAME     || "agenda_db",
  waitForConnections: true,
  connectionLimit: 10
});

app.get("/health", (_req, res) => res.json({ status: "ok" }));

app.get("/api/contatos", async (_req, res) => {
  const [rows] = await pool.query("SELECT * FROM contatos ORDER BY id DESC");
  res.json(rows);
});

app.post("/api/contatos", async (req, res) => {
  const { nome, email } = req.body;
  if (!nome || !email) return res.status(400).json({ error: "nome e email obrigatórios" });
  const [r] = await pool.query(
    "INSERT INTO contatos (nome, email) VALUES (?, ?)",
    [nome, email]
  );
  res.status(201).json({ id: r.insertId, nome, email });
});

app.delete("/api/contatos/:id", async (req, res) => {
  await pool.query("DELETE FROM contatos WHERE id = ?", [req.params.id]);
  res.status(204).end();
});

app.listen(3000, () => console.log("API Agenda ouvindo em :3000"));
JS

  # -------- Página HTML com formulário e tabela --------
  mkdir -p "${LAB1_DIR}/api/src/public"
  cat > "${LAB1_DIR}/api/src/public/index.html" <<'HTML'
<!doctype html>
<html lang="pt-br">
<head>
  <meta charset="utf-8" />
  <title>Agenda FIAP - CP2</title>
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <style>
    * { box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      background: #f4f6fa; margin: 0; padding: 24px; color: #222;
    }
    .wrapper { max-width: 820px; margin: 0 auto; }
    h1 { color: #ed0c6e; margin: 0 0 4px; }
    .subtitle { color: #666; margin-bottom: 24px; }
    .card {
      background: #fff; border-radius: 10px; padding: 20px 24px;
      box-shadow: 0 2px 8px rgba(0,0,0,.06); margin-bottom: 20px;
    }
    h2 { margin: 0 0 16px; font-size: 18px; color: #333; }
    form { display: grid; grid-template-columns: 1fr 1fr auto; gap: 12px; }
    label { font-size: 13px; color: #555; display: block; margin-bottom: 4px; }
    input {
      width: 100%; padding: 10px 12px; border: 1px solid #d0d4db;
      border-radius: 6px; font-size: 14px; outline: none;
    }
    input:focus { border-color: #ed0c6e; }
    button {
      background: #ed0c6e; color: #fff; border: 0; padding: 10px 18px;
      border-radius: 6px; cursor: pointer; font-weight: 600; align-self: end;
    }
    button:hover { background: #c20a5b; }
    button.del {
      background: transparent; color: #c20a5b; border: 1px solid #e6a6c2;
      padding: 5px 10px; font-size: 12px; font-weight: 500;
    }
    button.del:hover { background: #ffe7ef; }
    table { width: 100%; border-collapse: collapse; }
    th, td { padding: 10px 12px; text-align: left; border-bottom: 1px solid #eef0f4; }
    th { background: #fafbfd; font-size: 13px; color: #555; text-transform: uppercase; letter-spacing: .5px; }
    td.id { color: #888; width: 60px; }
    td.acao { width: 90px; text-align: right; }
    .empty { color: #999; text-align: center; padding: 24px; }
    .msg { padding: 10px 14px; border-radius: 6px; margin-bottom: 12px; display: none; }
    .msg.ok { background: #e6f7ec; color: #1a7f3c; display: block; }
    .msg.err { background: #fde8ec; color: #b0213a; display: block; }
    @media (max-width: 560px) { form { grid-template-columns: 1fr; } }
  </style>
</head>
<body>
  <div class="wrapper">
    <h1>Agenda de Contatos</h1>
    <p class="subtitle">Checkpoint 2 — FIAP Computação em Nuvem · LAB 1 (MySQL + Node.js + Nginx)</p>

    <div class="card">
      <h2>Adicionar contato</h2>
      <div id="msg" class="msg"></div>
      <form id="frm">
        <div>
          <label for="nome">Nome</label>
          <input id="nome" name="nome" placeholder="Ex.: Clara Reis" required />
        </div>
        <div>
          <label for="email">E-mail</label>
          <input id="email" name="email" type="email" placeholder="Clara@fiap.com.br" required />
        </div>
        <button type="submit">Salvar</button>
      </form>
    </div>

    <div class="card">
      <h2>Contatos cadastrados</h2>
      <table>
        <thead>
          <tr><th>ID</th><th>Nome</th><th>E-mail</th><th></th></tr>
        </thead>
        <tbody id="tbody">
          <tr><td colspan="4" class="empty">Carregando...</td></tr>
        </tbody>
      </table>
    </div>
  </div>

<script>
const tbody = document.getElementById("tbody");
const msg   = document.getElementById("msg");

function flash(text, ok = true) {
  msg.textContent = text;
  msg.className = "msg " + (ok ? "ok" : "err");
  setTimeout(() => { msg.className = "msg"; }, 3000);
}

async function carregar() {
  const r = await fetch("/api/contatos");
  const lista = await r.json();
  if (!lista.length) {
    tbody.innerHTML = '<tr><td colspan="4" class="empty">Nenhum contato cadastrado.</td></tr>';
    return;
  }
  tbody.innerHTML = lista.map(c => `
    <tr>
      <td class="id">#${c.id}</td>
      <td>${c.nome}</td>
      <td>${c.email}</td>
      <td class="acao"><button class="del" onclick="remover(${c.id})">Excluir</button></td>
    </tr>`).join("");
}

async function remover(id) {
  if (!confirm("Excluir este contato?")) return;
  await fetch("/api/contatos/" + id, { method: "DELETE" });
  flash("Contato removido.");
  carregar();
}

document.getElementById("frm").addEventListener("submit", async (e) => {
  e.preventDefault();
  const data = {
    nome:  document.getElementById("nome").value.trim(),
    email: document.getElementById("email").value.trim()
  };
  const r = await fetch("/api/contatos", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(data)
  });
  if (r.ok) {
    e.target.reset();
    flash("Contato adicionado com sucesso.");
    carregar();
  } else {
    flash("Erro ao adicionar contato.", false);
  }
});

carregar();
</script>
</body>
</html>
HTML

  cat > "${LAB1_DIR}/api/Dockerfile" <<'DOCKER'
FROM node:22-slim
WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev
COPY src ./src
EXPOSE 3000
CMD ["node", "src/server.js"]
DOCKER

  # -------- Script SQL de inicialização do MySQL --------
  cat > "${LAB1_DIR}/db/init/01-schema.sql" <<'SQL'
CREATE TABLE IF NOT EXISTS contatos (
  id    INT AUTO_INCREMENT PRIMARY KEY,
  nome  VARCHAR(120) NOT NULL,
  email VARCHAR(120) NOT NULL
);
INSERT INTO contatos (nome, email) VALUES
  ('Aluno FIAP', 'RM565225@fiap.com.br'),
  ('Aluno Dorivaldo', 'Dorivaldocordeiro@fiap.com.br');
SQL

  # -------- Nginx como reverse proxy --------
  cat > "${LAB1_DIR}/nginx/default.conf" <<'CONF'
server {
  listen 80;
  location / {
    proxy_pass http://agenda-api:3000;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
  }
}
CONF

  cat > "${LAB1_DIR}/nginx/Dockerfile" <<'DOCKER'
FROM nginx:1.27-alpine
COPY default.conf /etc/nginx/conf.d/default.conf
DOCKER

  # -------- compose.yaml (rede, volume, limites, restart, grace period) --------
  cat > "${LAB1_DIR}/compose.yaml" <<'YAML'
services:
  mysql-agenda:
    image: mysql:8.0
    container_name: mysql-agenda
    restart: unless-stopped
    stop_grace_period: 30s
    cpus: 1.0
    mem_limit: 512m
    environment:
      MYSQL_ROOT_PASSWORD: rootpass
      MYSQL_DATABASE: agenda_db
      MYSQL_USER: agenda
      MYSQL_PASSWORD: agenda123
    volumes:
      - agenda-mysql-data:/var/lib/mysql
      - ./db/init:/docker-entrypoint-initdb.d
    networks:
      - agenda-net
    healthcheck:
      test: ["CMD", "mysqladmin", "ping", "-h", "127.0.0.1", "-prootpass"]
      interval: 10s
      timeout: 5s
      retries: 10
      start_period: 20s

  agenda-api:
    build:
      context: ./api
      dockerfile: Dockerfile
    image: agenda-api:1.0
    container_name: agenda-api
    restart: unless-stopped
    stop_grace_period: 20s
    cpus: 0.50
    mem_limit: 256m
    environment:
      DB_HOST: mysql-agenda
      DB_PORT: 3306
      DB_USER: agenda
      DB_PASSWORD: agenda123
      DB_NAME: agenda_db
    networks:
      - agenda-net
    depends_on:
      mysql-agenda:
        condition: service_healthy

  agenda-nginx:
    build:
      context: ./nginx
      dockerfile: Dockerfile
    image: agenda-nginx:1.0
    container_name: agenda-nginx
    restart: unless-stopped
    stop_grace_period: 10s
    cpus: 0.25
    mem_limit: 128m
    ports:
      - "8089:80"
    networks:
      - agenda-net
    depends_on:
      - agenda-api

volumes:
  agenda-mysql-data:
    name: agenda-mysql-data

networks:
  agenda-net:
    name: agenda-net
YAML

  log "LAB 1 preparado."
}

run_lab1() {
  log "Subindo stack do LAB 1 (docker compose up -d --build)"
  (cd "${LAB1_DIR}" && docker compose up -d --build)

  log "Aguardando MySQL ficar healthy..."
  for i in {1..30}; do
    status=$(docker inspect -f '{{.State.Health.Status}}' mysql-agenda 2>/dev/null || echo "starting")
    [[ "${status}" == "healthy" ]] && break
    sleep 2
  done

  log "Containers em execução:"
  docker compose -f "${LAB1_DIR}/compose.yaml" ps

  log "Validando aplicação via Nginx (http://localhost:8089)"
  sleep 3
  curl -fsS http://localhost:8089/api/contatos || warn "API ainda não respondeu; tente novamente em alguns segundos."
  echo
  log "Abra no navegador: http://localhost:8089"

  log "Rede e volume criados:"
  docker network ls | grep agenda-net  || true
  docker volume  ls | grep agenda-mysql-data || true
}

down_lab1() {
  log "Derrubando LAB 1"
  (cd "${LAB1_DIR}" && docker compose down -v) || true
}

usage() {
  cat <<USAGE
Uso: ./lab1.sh <comando>

Comandos:
  up       Prepara arquivos e sobe a stack do LAB 1 (default)
  prepare  Apenas gera os arquivos (Dockerfiles, compose.yaml, código)
  down     Derruba a stack e remove o volume
  status   Mostra containers, rede e volume
  logs     Exibe logs da stack
USAGE
}

main() {
  check_docker
  local cmd="${1:-up}"
  case "${cmd}" in
    up)      prepare_lab1; run_lab1 ;;
    prepare) prepare_lab1 ;;
    down)    down_lab1 ;;
    status)
      docker compose -f "${LAB1_DIR}/compose.yaml" ps || true
      docker network ls | grep agenda-net || true
      docker volume  ls | grep agenda-mysql-data || true
      ;;
    logs)    (cd "${LAB1_DIR}" && docker compose logs -f) ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
  log "Concluído."
}

main "$@"
