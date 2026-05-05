FROM node:18-bullseye AS build

WORKDIR /app
RUN apt-get update && apt-get install -y python3 make g++ git && rm -rf /var/lib/apt/lists/*

COPY package*.json ./
RUN npm ci

COPY . .
RUN npx gulp deploy

FROM taigaio/taiga-front:6.10.0
COPY --from=build /app/dist/ /usr/share/nginx/html/

