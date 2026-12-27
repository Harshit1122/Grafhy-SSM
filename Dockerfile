# The website next to the app. It calls the app under its own address.
FROM node:22 AS blink-website
WORKDIR /app
COPY . .
RUN cd 'client' && find . -name node_modules -prune -o -type f \( -name '*.js' -o -name '*.jsx' -o -name '*.ts' -o -name '*.tsx' -o -name '*.mjs' -o -name '*.vue' -o -name '*.svelte' -o -name '*.astro' -o -name '*.html' \) ! -name '*.config.*' -print0 | xargs -0 sed -i -e 's|http://localhost:9999\([^0-9A-Za-z.:-]\)|/blink-api\1|g' -e 's|http://localhost:9999$|/blink-api|'
RUN cd 'client' && npm install -g pnpm@7 && pnpm install --frozen-lockfile
RUN cd 'client' && pnpm run build

FROM python:3.12
ENV PYTHONUNBUFFERED=1
WORKDIR /app
COPY server/requirements.txt ./server/
RUN cd server && pip install --no-cache-dir -r requirements.txt
COPY . .
RUN useradd --create-home app && find /app -path "*/node_modules" -prune -o -exec chown -h app:app {} +
USER app

# Added by Blink: what the app needs besides itself
COPY --from=busybox:stable-musl /bin/busybox /blink/busybox
COPY blink/start.sh /blink/start.sh
COPY --from=caddy:2 /usr/bin/caddy /blink/caddy
COPY blink/Caddyfile /blink/Caddyfile
COPY --from=blink-website /app/client/dist /blink/website
LABEL blink.website="yes"
EXPOSE 8080
# Blink runs file storage next to the app, with these host names
LABEL blink.files="minio"
LABEL blink.files.buckets="grafhy"
LABEL blink.files.login="docker-compose.yml"

CMD ["/blink/busybox","sh","/blink/start.sh","sh","-c","cd server && exec uvicorn main:app --host 0.0.0.0 --port 8000"]
