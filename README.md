# Checkpoint 2 (CP-2) — Computação em Nuvem · FIAP

Repositório com os entregáveis dos **LABs 1 e 2** do Checkpoint 2.

- **Aluno:** Dorivaldo Cordeiro
- **RM:** 565225
- **Professor:** Paulo Renan dos Santos Ferrari Bessa
- **Data:** 23/04/2026

## Estrutura

| Arquivo / Pasta | Descrição |
|---|---|
| [`lab1.sh`](lab1.sh) | Script que monta e executa o LAB 1 |
| [`lab2.sh`](lab2.sh) | Script que monta e executa o LAB 2 |
| [`LAB1.md`](LAB1.md) | Passo a passo + prints do LAB 1 |
| [`LAB2.md`](LAB2.md) | Passo a passo + prints do LAB 2 |
| `lab1-stack-agenda/` | Código-fonte, Dockerfiles e `compose.yaml` do LAB 1 (gerado por `lab1.sh`) |
| `lab2-node-multistage/` | Código-fonte e Dockerfile multi-stage do LAB 2 (gerado por `lab2.sh`) |

## LAB 1 — Stack via docker compose

Stack `MySQL 8 + API Node.js/Express + Nginx (reverse proxy)` com:

- Rede Docker dedicada (`agenda-net`)
- Volume persistente (`agenda-mysql-data`)
- Limites de **CPU**, **memória**, **restart policy** e **stop grace period** por serviço
- Interface web em **http://localhost:8089** (formulário + tabela de contatos)

Detalhes e prints em [LAB1.md](LAB1.md).

## LAB 2 — Imagem Node.js multi-stage + Docker Hub

Aplicação Node.js/TypeScript com:

- **Dockerfile multi-stage** (build `node:22` → runtime `node:22-slim`)
- Controle de dependências (`--omit=dev`), `.dockerignore`, ordem de cache otimizada
- Imagem versionada `1.0.0` + tag `latest`
- **Push para Docker Hub** e execução via `docker run` com volume persistente
- Interface web em **http://localhost:3000**

Detalhes e prints em [LAB2.md](LAB2.md).

## Como rodar

Pré-requisitos: macOS + Docker Desktop em execução.

```bash
# LAB 1
./lab1.sh

# LAB 2 (troque o usuário do Docker Hub)
DOCKERHUB_USER=seulogin ./lab2.sh
```
