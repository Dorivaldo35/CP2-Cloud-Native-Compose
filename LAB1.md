# LAB 1 — Stack `MySQL + Node.js + Nginx` via docker compose

## Objetivo
Subir uma stack de aplicação com **mais de um service** usando `docker compose`, com **rede própria**, **volume persistente** e **limites de CPU/memória**, **restart policy** e **stop grace period**.

## Arquitetura

```
            ┌─────────────┐
 Browser ──▶│  Nginx :80  │◀── reverse proxy
            └──────┬──────┘
                   │ agenda-net
            ┌──────▼──────┐
            │  Node API   │  (Express + mysql2)
            └──────┬──────┘
                   │ agenda-net
            ┌──────▼──────┐
            │  MySQL 8.0  │  ── volume agenda-mysql-data
            └─────────────┘
```

## Services e requisitos atendidos

| Service       | CPU | Memória | Restart          | Stop grace | Observações |
|---------------|-----|---------|------------------|------------|-------------|
| `mysql-agenda`| 1.0 | 512m    | `unless-stopped` | 30s        | Healthcheck, volume `agenda-mysql-data`, seed SQL em `db/init` |
| `agenda-api`  | 0.5 | 256m    | `unless-stopped` | 20s        | Build via `api/Dockerfile`, depende do MySQL *healthy* |
| `agenda-nginx`| 0.25| 128m    | `unless-stopped` | 10s        | Proxy na porta `8089:80` |

- **Rede dedicada:** `agenda-net`
- **Volume persistente:** `agenda-mysql-data` montado em `/var/lib/mysql`

## Passo a passo

### 1. Pré-requisitos
- Docker Desktop em execução.

### 2. Gerar arquivos e subir a stack
Na raiz do repositório:
```bash
./lab1.sh
```
O script cria `lab1-stack-agenda/` (Dockerfiles, código da API, `compose.yaml`), executa `docker compose up -d --build` e aguarda o MySQL ficar *healthy*.

### 3. Validar
- **Frontend:** <http://localhost:8089>
- **API JSON:** <http://localhost:8089/api/contatos>
- **Health:** <http://localhost:8089/health> (via API direta dentro da rede)

### 4. Comandos úteis
```bash
./lab1.sh status      # containers, rede e volume
./lab1.sh logs        # logs em tempo real
docker ps             # containers ativos
docker network ls     # confirma rede agenda-net
docker volume ls      # confirma volume agenda-mysql-data
./lab1.sh down        # derruba a stack
```

## Prints de execução

> Substitua os blocos abaixo pelos seus screenshots arrastando as imagens no GitHub ou no VS Code sobre o `![...](...)`.

### Interface web (formulário + tabela)
![Frontend LAB 1](prints/lab1-frontend.png)

### Containers em execução
```bash
docker compose ps
```
![docker compose ps](prints/lab1-ps.png)

### Rede e volume
```bash
docker network ls | grep agenda-net
docker volume  ls | grep agenda-mysql-data
```
![Rede e volume](prints/lab1-net-vol.png)

### Limites de CPU/memória e restart
```bash
docker inspect mysql-agenda --format='{{json .HostConfig.Resources}}{{println}}{{json .HostConfig.RestartPolicy}}'
```
![Inspect limites](prints/lab1-inspect.png)
