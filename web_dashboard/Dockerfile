FROM node:20-alpine AS build

WORKDIR /web
COPY web_dashboard/package.json web_dashboard/package-lock.json* ./
RUN npm ci
COPY web_dashboard/ ./
RUN npm run build

FROM nginx:1.27-alpine

COPY deployment/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=build /web/dist /usr/share/nginx/html

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
