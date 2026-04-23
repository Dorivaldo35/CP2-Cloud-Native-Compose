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
