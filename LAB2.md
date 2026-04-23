# LAB 2 — Imagem Node.js **multi-stage** + Docker Hub

## Objetivo
Construir a imagem de uma aplicação Node.js/TypeScript aplicando **boas práticas** (multi-stage, versionamento, controle de dependências, ordem de cache, `.dockerignore`), publicar em **registry público (Docker Hub)** e executar via `docker run` com volume persistente.

## Boas práticas aplicadas

| Prática | Como |
|---|---|
| Multi-stage build | `FROM node:22 AS build` + `FROM node:22-slim AS runtime` (runtime sem ferramentas de build) |
| Controle de dependências | `npm install --omit=dev` + `npm cache clean --force` no runtime |
| Ordem de cache | Copia `package.json` e instala *antes* do código, evitando invalidação por mudança no `src/` |
| `.dockerignore` | Exclui `node_modules`, `dist`, `.git`, logs, README |
| Versionamento | Imagem com tag semântica `1.0.0` + tag `latest` |
| Imagem enxuta | Runtime `node:22-slim` (centenas de MB menor que `node:22`) |
| Volume persistente | `VOLUME ["/data"]` no Dockerfile + volume nomeado `lab2-data` no `docker run` |
| Limites de recurso | `--cpus="0.5" --memory="256m"` no `docker run` |
| Restart policy | `--restart unless-stopped --stop-timeout 15` |

## Passo a passo

### 1. Pré-requisitos
- Docker Desktop em execução.
- Conta no Docker Hub.

### 2. Gerar arquivos, buildar, fazer push e executar
Na raiz do repositório (troque `seulogin` pelo seu usuário Docker Hub):
```bash
DOCKERHUB_USER=seulogin ./lab2.sh
```

O script:
1. Cria `lab2-node-multistage/` com `Dockerfile`, `package.json`, `tsconfig.json`, `.dockerignore` e código-fonte TypeScript.
2. Executa `docker build` com as tags `seulogin/lab-node-multistage:1.0.0` e `:latest`.
3. Pede `docker login` e faz `docker push` das duas tags.
4. Roda o container com `docker run`, limites, restart policy e volume `lab2-data` montado em `/data`.

### 3. Comandos individuais (alternativa)
```bash
./lab2.sh build                 # apenas builda
DOCKERHUB_USER=seulogin ./lab2.sh push    # login + push
./lab2.sh run                   # executa container
./lab2.sh down                  # remove container + volume
```

### 4. Validar
- **Frontend:** <http://localhost:3000>
- O contador de visitas fica salvo em `/data/visits.json` dentro do volume `lab2-data`. Parar e recriar o container mantém o valor.

## Prints de execução

> Substitua os blocos abaixo pelos seus screenshots.

### Interface web (dashboard com contador)
![Frontend LAB 2](prints/lab2-frontend.png)

### Build da imagem multi-stage
```bash
docker build -t seulogin/lab-node-multistage:1.0.0 .
```
![docker build](prints/lab2-build.png)

### Imagem no Docker Hub (registry público)
> Print da página `hub.docker.com/r/<seu-usuario>/lab-node-multistage`
![Docker Hub](prints/lab2-dockerhub.png)

### Container em execução
```bash
docker ps --filter name=lab-node-multistage
docker inspect lab-node-multistage --format='{{json .HostConfig.Resources}}'
```
![docker ps](prints/lab2-ps.png)

### Volume persistente
```bash
docker volume ls | grep lab2-data
docker volume inspect lab2-data
```
![volume](prints/lab2-volume.png)
