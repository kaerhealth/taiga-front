ARG TAIGA_FRONT_IMAGE=taigaio/taiga-front:latest
FROM node:18-bullseye AS build

WORKDIR /app
RUN apt-get update && apt-get install -y python3 make g++ git && rm -rf /var/lib/apt/lists/*

COPY package*.json ./
RUN npm install

COPY . .
RUN npx gulp deploy

FROM ${TAIGA_FRONT_IMAGE}
COPY --from=build /app/dist/ /usr/share/nginx/html/

