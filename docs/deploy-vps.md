# VPS: wolkcoworking.ru (Ubuntu 22.04)

Один раз на сервере, дальше — автодеплой с **push в `main`** (workflow `.github/workflows/deploy-vps.yml`).

## Предварительно

- Пользователь `deploy` входит по SSH-ключу.
- DNS: `A` для `wolkcoworking.ru` и при необходимости `www` → IP VPS.

## 1. Bootstrap (один раз)

С ПК:

```bash
ssh -i ~/.ssh/id_ed25519_wolk deploy@62.173.143.209
```

На VPS:

```bash
git clone https://github.com/SergeiKorol/coworking.git /tmp/coworking-bootstrap
bash /tmp/coworking-bootstrap/deploy/bootstrap-ubuntu.sh
```

Или после клонирования в `/var/www/coworking` — снова запустить `bash deploy/bootstrap-ubuntu.sh` из корня репо.

## 2. Секреты приложения

```bash
nano /var/www/coworking/.env
```

Минимум:

```env
FLASK_SECRET_KEY=длинная-случайная-строка
ADMIN_USERNAME=admin
ADMIN_PASSWORD=надёжный-пароль
DATABASE_URL=sqlite:////var/www/coworking/instance/coworking.db
TIMEZONE=Europe/Moscow
```

База **сохраняется** между рестартами (в отличие от Amvera `db_init`).

```bash
cd /var/www/coworking
set -a && source .env && set +a
export FLASK_APP=wsgi.py
.venv/bin/flask db upgrade
sudo systemctl start coworking
```

Проверка: `curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:5000/availability`

## 3. HTTPS

Когда DNS отвечает с VPS:

```bash
sudo certbot --nginx -d wolkcoworking.ru -d www.wolkcoworking.ru
```

## 4. GitHub Actions

Репозиторий → **Settings → Secrets and variables → Actions**:

| Secret | Значение |
|--------|----------|
| `VPS_HOST` | `62.173.143.209` |
| `VPS_USER` | `deploy` |
| `SSH_PRIVATE_KEY` | содержимое **приватного** ключа `id_ed25519_wolk` |

После **push в `main`** workflow выполнит `deploy/remote-deploy.sh` на сервере.

## 5. Бэкап SQLite

Пример cron (от root или deploy):

```bash
0 3 * * * cp /var/www/coworking/instance/coworking.db /var/www/coworking/instance/backup-$(date +\%F).db
```

## Отличие от Amvera / Replit

- Запуск: **gunicorn** через **systemd**, без `python -m app.db_init`.
- Статика: nginx отдаёт `/static/` напрямую.