# wibe-studio: Final Project Cloud Engineer

Final project bootcamp Cloud Engineer Digital Skola.
Nama: **Muhammad Dede Angie Wibowo**

Di project ini saya deploy website wibe-studio (React + Vite) ke **AWS EC2** pakai Docker. Deploy-nya otomatis lewat **GitHub Actions** setiap ada push ke branch `main`. Selain itu saya tambahkan load balancer (Caddy), monitoring (Prometheus + Grafana), logging (Loki), dan scaling beberapa container.

Base project dari [codebucks27/wibe-studio](https://github.com/codebucks27/wibe-studio). Bagian Docker, pipeline, deployment, monitoring, dan lain-lain saya setup sendiri.

**Link:**
- Website: http://IP-ELASTIC-KAMU
- Pipeline: https://github.com/lifeee18/wibe-studio/actions
- Grafana: http://IP-ELASTIC-KAMU:3000 (cuma bisa dibuka dari IP saya)

---

## Arsitektur

```
push ke main
    |
GitHub Actions
    1. build & test   -> npm ci, npm run build, npm test, build image, test container
    2. push image     -> ghcr.io/lifeee18/wibe-studio
    3. deploy         -> ssh ke EC2, docker compose pull & up
    |
AWS EC2 (Ubuntu 24.04, t3.small) + Docker Compose
    Caddy :80/:443  --->  app-1, app-2, ... (nginx, port 8080)
    Prometheus  <- metrics Caddy + node-exporter (cpu, ram, disk, network)
    Promtail    -> Loki (log semua container)
    Grafana :3000 -> dashboard "Wibe Studio - Monitoring"
```

## Tools yang dipakai

- React 19 + Vite
- Docker (multi-stage build), Docker Compose
- GitHub Actions + GitHub Container Registry (GHCR)
- AWS EC2, Security Group, Elastic IP
- Caddy (reverse proxy, load balancer, https otomatis)
- Prometheus, node-exporter, Grafana
- Loki + Promtail

## Struktur folder

```
.github/workflows/ci-cd.yml   pipeline ci/cd
Dockerfile                    build react lalu serve pakai nginx
docker-compose.yml            semua service (app, caddy, monitoring)
.env.example                  contoh env (.env asli tidak di-commit)
nginx/default.conf            config nginx di container app
caddy/Caddyfile               config load balancer
monitoring/                   config prometheus, loki, promtail, grafana + dashboard
scripts/setup-server.sh       script setup awal EC2
scripts/smoke-test.mjs        test hasil build
src/                          source code react
```

## CI/CD

Pipeline ada di `.github/workflows/ci-cd.yml` dan jalan setiap push ke `main` (bisa juga manual lewat tombol Run workflow). Isinya 3 job:

1. **Build & Test**: install dependency, build, smoke test (cek `index.html` dan file js hasil build), validasi docker-compose, build image, lalu jalankan container dan cek `/health`.
2. **Push Docker Image**: push image ke GHCR dengan tag `latest` dan commit SHA.
3. **Deploy ke AWS EC2**: SSH ke server, pull repo, pull image baru, `docker compose up -d`, lalu cek health.

Kalau PR ke `main`, yang jalan cuma job Build & Test.

Secrets yang dipakai (Settings > Secrets and variables > Actions):

| Nama | Isi |
|---|---|
| `SSH_HOST` | Elastic IP EC2 |
| `SSH_USER` | `deploy` |
| `SSH_PRIVATE_KEY` | private key khusus deploy |
| `APP_URL` (variable) | `http://elastic-ip` |

Untuk login ke GHCR pakai `GITHUB_TOKEN` bawaan, jadi tidak perlu bikin token sendiri.

## Cara deploy

**1. Launch EC2**
- AMI Ubuntu Server 24.04 LTS, instance type `t3.small`, storage 20 GB gp3
- Security group:
  - SSH 22 dari 0.0.0.0/0 (dibutuhkan runner GitHub Actions, login cuma bisa pakai key)
  - HTTP 80 dan HTTPS 443 dari 0.0.0.0/0
  - TCP 3000 (Grafana) cuma dari IP saya (`My IP`)
- Pasang Elastic IP supaya IP-nya tidak ganti-ganti

**2. Bikin SSH key buat deploy** (di laptop)
```bash
ssh-keygen -t ed25519 -C "github-actions-deploy" -f gh-deploy -N ""
```

**3. Setup server** (SSH ke EC2 sebagai `ubuntu`)
```bash
curl -fsSL https://raw.githubusercontent.com/lifeee18/wibe-studio/main/scripts/setup-server.sh -o setup-server.sh
bash setup-server.sh https://github.com/lifeee18/wibe-studio.git "isi gh-deploy.pub"
sudo nano /opt/wibe-studio/.env    # ganti GRAFANA_ADMIN_PASSWORD
```

**4.** Isi secrets di GitHub, lalu push atau Run workflow.

Kalau mau coba jalan di lokal:
```bash
cp .env.example .env
docker compose up -d --build
```

## Monitoring & logging

Dashboard **Wibe Studio - Monitoring** otomatis ke-load di Grafana (folder Final Project). Panelnya:
- status web (UP/DOWN), error rate 5xx, request per detik, uptime server
- grafik request per status code, latency p50 & p95
- CPU, memory, disk, network EC2
- log Caddy & app dari Loki

Log juga bisa dicek di Explore > Loki, contoh query: `{service="caddy"}`.

<!-- ganti dengan screenshot dashboard kamu -->
![dashboard grafana](docs/dashboard.png)

## Security

- Secret (SSH key, host) disimpan di GitHub Secrets, tidak ada yang di-hardcode di repo
- Password Grafana ada di `.env` di server (permission 600) dan `.env` masuk `.gitignore`
- Port Grafana di security group cuma dibuka untuk IP saya. Prometheus & Loki tidak di-expose ke luar
- Sign up dan akses anonymous Grafana dimatikan
- Container app jalan pakai user non-root (nginx-unprivileged), read-only, `no-new-privileges`, ada limit CPU/RAM
- GitHub Actions masuk ke server pakai user `deploy` dan key khusus, bukan key utama
- Security headers dari Caddy (`X-Frame-Options`, `X-Content-Type-Options`, `Referrer-Policy`)
- Kalau pakai domain, Caddy otomatis pasang HTTPS

## Scaling

Default jalan 2 container app (`APP_REPLICAS=2` di `.env`). Caddy otomatis membaca semua container app lewat DNS Docker, lalu membagi request secara round robin.

Contoh scale ke 4:
```bash
cd /opt/wibe-studio
sudo -u deploy docker compose up -d --scale app=4 --no-build
for i in $(seq 1 8); do curl -s http://localhost/health; echo; done
```
Nilai `host` di output berganti-ganti, artinya request sudah tersebar ke container yang berbeda.

Scaling vertikal tinggal ganti instance type EC2 (misal t3.small ke t3.medium). Ke depannya bisa dikembangkan pakai Auto Scaling Group + Application Load Balancer.

## Kendala yang sempat ditemui

- `npm ci` error karena `react-locomotive-scroll` masih minta peer dependency React 18, sedangkan project pakai React 19. Solusinya tambah `.npmrc` berisi `legacy-peer-deps=true`.
- Waktu scale, awalnya terlihat seperti request cuma masuk ke 1 container. Ternyata karena saya ngetes dengan curl `/` dan `/health` bergantian, jadi masing-masing selalu kena container yang sama (round robin). Setelah dites `/health` saja, request kebagi rata.
- Instance dengan RAM 1 GB terlalu mepet buat Grafana + Loki, jadi saya pakai t3.small dan tambah swap 1 GB.
