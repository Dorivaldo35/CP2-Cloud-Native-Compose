#!/usr/bin/env bash
# ============================================================================
# Checkpoint 2 (CP-2) - Computação em Nuvem - FIAP
# Script para montagem e execução dos LABs 1 e 2 (macOS)
#
# LAB 1 : Stack com múltiplos services via docker compose
#         (MySQL + API Node.js + Nginx), rede dedicada, volume persistente,
#         limites de CPU/Memória, restart policy e stop_grace_period.
#
# LAB 2 : Imagem Node.js com Dockerfile multi-stage (boas práticas),
#         tagueamento versionado, push para Docker Hub e docker run
#         com volume persistente.
#
# Pré-requisitos (macOS):
#   - Docker Desktop instalado e em execução
#   - Conta no Docker Hub (para o push do LAB 2)
# ============================================================================

set -euo pipefail

# --------------------------------------------------------------------------
# Parâmetros editáveis
# --------------------------------------------------------------------------
BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB1_DIR="${BASE_DIR}/lab1-stack-agenda"
LAB2_DIR="${BASE_DIR}/lab2-node-multistage"

# Altere DOCKERHUB_USER para o seu usuário do Docker Hub antes de rodar o LAB 2
DOCKERHUB_USER="${DOCKERHUB_USER:-seuusuario}"
IMAGE_NAME="lab-node-multistage"
IMAGE_TAG="1.0.0"
FULL_IMAGE="${DOCKERHUB_USER}/${IMAGE_NAME}:${IMAGE_TAG}"

# --------------------------------------------------------------------------
# Utilitários
# --------------------------------------------------------------------------
log()  { printf "\n\033[1;36m[CP2]\033[0m %s\n" "$*"; }
warn() { printf "\n\033[1;33m[AVISO]\033[0m %s\n" "$*"; }
die()  { printf "\n\033[1;31m[ERRO]\033[0m %s\n" "$*" >&2; exit 1; }

check_docker() {
  command -v docker >/dev/null 2>&1 || die "Docker não encontrado. Instale o Docker Desktop."
  docker info >/dev/null 2>&1 || die "Docker não está em execução. Abra o Docker Desktop."
}

# ============================================================================
# LAB 1 - Stack Agenda (MySQL + API Node.js + Nginx) via docker compose
# ============================================================================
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
const mysql   = require("mysql2/promise");

const app  = express();
app.use(express.json());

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

app.get("/contatos", async (_req, res) => {
  const [rows] = await pool.query("SELECT * FROM contatos ORDER BY id DESC");
  res.json(rows);
});

app.post("/contatos", async (req, res) => {
  const { nome, email } = req.body;
  const [r] = await pool.query(
    "INSERT INTO contatos (nome, email) VALUES (?, ?)",
    [nome, email]
  );
  res.status(201).json({ id: r.insertId, nome, email });
});

app.listen(3000, () => console.log("API Agenda ouvindo em :3000"));
JS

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
  ('Aluno FIAP', 'aluno@fiap.com.br'),
  ('Professor Paulo', 'profpaulo.bessa@fiap.com.br');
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

  log "Validando API via Nginx (http://localhost:8089/contatos)"
  sleep 3
  curl -fsS http://localhost:8089/contatos || warn "API ainda não respondeu; tente novamente em alguns segundos."

  log "Rede e volume criados:"
  docker network ls | grep agenda-net  || true
  docker volume  ls | grep agenda-mysql-data || true
}

down_lab1() {
  log "Derrubando LAB 1"
  (cd "${LAB1_DIR}" && docker compose down -v) || true
}
