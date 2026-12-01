# Нагрузочное тестирование LedgerPay

## Быстрый старт (≈10 минут)

```bash
./vendor/bin/sail up -d
./vendor/bin/sail artisan migrate:fresh --seed
./vendor/bin/sail artisan horizon          # отдельный терминал — нужен для deposit/hot
```

В `.env` (только изолированное окружение, **не production**):

```dotenv
PERFORMANCE_TOOLING_ENABLED=true
PERFORMANCE_RELAXED_RATE_LIMITS=true

# k6 (подхватывается compose.yaml и make perf-*)
API_TOKEN="99|…"                        # Sanctum access_token — в кавычках (символ |)
K6_EMAIL=admin@ledgerpay.test
K6_PASSWORD=StrongPassword123!
TARGET_ACCOUNT_UUID=
HOT_ACCOUNT_UUID=

# Локальный sanity на слабом железе (WSL и т.п.); иначе make perf-read часто падает по p95
RATE=3
DURATION=30s
PRE_ALLOCATED_VUS=50
MAX_VUS=200
```

Получить `API_TOKEN` и UUID (нужен **backoffice** — иначе list `accounts`/`transactions` даст 403):

```bash
./vendor/bin/sail exec laravel.test curl -s http://localhost/api/v1/auth/login \
  -H 'Content-Type: application/json' -H 'Accept: application/json' \
  -d '{"email":"admin@ledgerpay.test","password":"StrongPassword123!","device_name":"k6"}'
```

Скопируйте поле `access_token` (`id|secret`) в `.env` как `API_TOKEN="…"`. После каждого `migrate:fresh --seed` токен нужно обновить.

UUID счёта (с тем же admin-токеном), при наличии `jq`:

```bash
curl -s http://localhost:8080/api/v1/accounts \
  -H "Authorization: Bearer $API_TOKEN" -H 'Accept: application/json' \
  | jq -r '.data[0].uuid'
```

Без `jq`: см. ответ login/accounts глазами или `performance:export-fixtures` ниже.

```bash
./vendor/bin/sail artisan config:clear
```

**Smoke (без токена):**

```bash
make perf-smoke
```

**Сценарии с auth (из корня репо, env из `.env`):**

```bash
make perf-read
make perf-money    # нужны TARGET_ACCOUNT_UUID
make perf-hot      # нужны HOT_ACCOUNT_UUID
```

**Ожидание локального sanity (`RATE=3`, `DURATION=30s`):**

- smoke: checks ≈ 100%, `http_req_failed` ≈ 0%
- read: checks ≈ 100% (**все три GET** в итерации: `me`, list `transactions`, list `accounts`)
- money/hot: `acceptance_errors` / `hot_account_errors` ≈ 0%, `dropped_iterations` = 0
- `make` завершается с **exit code 0** (пороги k6 в сценариях)

JSON-отчёт по умолчанию идёт в **stdout**; файл в `load-tests/results/` — только при заданном `RESULT_FILE` (см. [Результаты](#результаты)).

См. также: [чеклист](checklist.md), [шаблон отчёта](benchmark-template.md), [SQL-профилирование](sql-explain.md). Полная последовательность прогонов — [ниже](#порядок-проведения-серии-тестов-чеклист).

---

## Порядок проведения серии тестов (чеклист)

Используйте один и тот же стенд для сравнимых baseline. После серии перенесите цифры в [benchmark-template.md](benchmark-template.md) (без токенов в git).

### A. До нагрузки (один раз на сессию)

```bash
cd /path/to/ledgerpay-platform

./vendor/bin/sail up -d
# ./vendor/bin/sail --profile observability up -d   # опционально

./vendor/bin/sail artisan config:clear
./vendor/bin/sail artisan migrate:status
./vendor/bin/sail artisan horizon:status

# отдельный терминал:
./vendor/bin/sail artisan horizon
# schedule:work — только если нужны outbox/inbox dispatch во время теста

./vendor/bin/sail artisan ledgerpay:metrics:refresh
./vendor/bin/sail artisan reconciliation:run    # ожидается SUCCESS (exit 0)
```

Проверьте корневой `.env`: `PERFORMANCE_TOOLING_ENABLED=true`, `PERFORMANCE_RELAXED_RATE_LIMITS=true`, `API_TOKEN` (admin, в кавычках), UUID счетов, `RATE` / `DURATION` для локального sanity.

Проверка токена (из shell, подставьте токен из `.env`):

```bash
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080/api/v1/auth/me \
  -H "Authorization: Bearer $API_TOKEN" -H 'Accept: application/json'
# ожидается 200
```

**`GIT_SHA` и `RUN_ID`:** в файле `.env` **не** выполняется shell-подстановка `$(git …)` / `$(date …)` — в k6 уйдёт буквальная строка. Задайте в shell перед прогоном:

```bash
export GIT_SHA="$(git rev-parse --short HEAD)"
export RUN_ID="bench-$(date +%Y%m%d-%H%M%S)"
```

или укажите фиксированные значения в `.env` (`GIT_SHA=a1b2c3d`, `RUN_ID=read-baseline-001`).

### B. Прогоны k6 (по одному сценарию)

На каждый прогон задайте уникальные `SCENARIO`, `RESULT_FILE`; для **money** / **hot** — новый `RUN_ID`.

| Шаг | Команда | Переменные в `.env` |
|-----|---------|---------------------|
| 1 | `make k6-v` | — |
| 2 | `make perf-smoke` | токен не нужен |
| 3 | `make perf-read` | `SCENARIO`, `RESULT_FILE`, `RATE`, `DURATION` |
| 4 | `make perf-money` | + `TARGET_ACCOUNT_UUID`, новый `RUN_ID` |
| 5 | `make perf-hot` | + `HOT_ACCOUNT_UUID`, новый `RUN_ID` |

Пример блока в `.env` для read (остальные сценарии — закомментируйте / раскомментируйте по очереди):

```dotenv
SCENARIO=local-read-baseline
RESULT_FILE=/app/load-tests/results/local-read-baseline.json
RUN_ID=read-baseline-001
```

Между **money** и **hot** дождитесь обработки очередей (Horizon).

### C. После нагрузки

```bash
./vendor/bin/sail artisan ledgerpay:metrics:refresh
./vendor/bin/sail artisan reconciliation:run
```

Сохраните JSON из `load-tests/results/`, при необходимости снимки Grafana/Jaeger. Сводку для портфолио — в README или `docs/performance/reports/` (без секретов).

### D. Переключение сценария в `.env`

Меняйте активный тройник `SCENARIO` / `RESULT_FILE` / `RUN_ID`. `./vendor/bin/sail artisan config:clear` нужен при изменении **`PERFORMANCE_*`**; при смене только k6-переменных достаточно перезапуска `make perf-*` (compose читает `.env` при каждом `run`).

---

## Назначение

В этом документе описывается порядок проведения воспроизводимых экспериментов по оценке производительности LedgerPay.

Цель — измерить следующие показатели:

- Задержка HTTP-запросов
- Пропускная способность
- Доля ошибок
- Производительность обработки очередей
- Объём необработанных записей Outbox
- Объём необработанных записей Inbox
- Производительность моделей чтения (Read Models)
- Конкуренция за блокировки в PostgreSQL
- Соблюдение финансовых инвариантов

---

## Окружение

Выполняйте все нагрузочные тесты в изолированном окружении.

Никогда не проводите тесты производительности операций по движению денежных средств на счетах в **production**.

---

## Переменные окружения

### Laravel (`PERFORMANCE_*`)

| Переменная | Назначение |
|------------|------------|
| `PERFORMANCE_TOOLING_ENABLED` | Разрешает `performance:export-fixtures` и `performance:explain`. В `production` Artisan-команды всё равно заблокированы. |
| `PERFORMANCE_RELAXED_RATE_LIMITS` | Только вместе с `ENABLED=true`: повышает лимиты [ADR-008](../architecture/adr-008-rate-limiting-abuse-protection.md) для API и money movement. Без этого k6 при высоком `RATE` получает **HTTP 429**. |

Пример:

```dotenv
PERFORMANCE_TOOLING_ENABLED=true
PERFORMANCE_RELAXED_RATE_LIMITS=true
```

Опционально (есть дефолты в `config/performance.php`):

```dotenv
PERFORMANCE_API_GLOBAL_PER_MINUTE=6000
PERFORMANCE_MONEY_PER_MINUTE=600
PERFORMANCE_MONEY_PER_HOUR=50000
```

После правки `.env`: `./vendor/bin/sail artisan config:clear`.

### k6 (корневой `.env` → `compose.yaml`, сервис `k6`)

| Переменная | Назначение |
|------------|------------|
| `API_TOKEN` | Sanctum Bearer; **рекомендуется** для всех сценариев с auth (без него k6 логинится сам и упирается в `throttle:auth`) |
| `K6_EMAIL` / `K6_PASSWORD` | Пробрасываются в k6 как `EMAIL` / `PASSWORD` (fallback-login) |
| `TARGET_ACCOUNT_UUID` | Обязателен для `money-movement.js` |
| `HOT_ACCOUNT_UUID` | Обязателен для `hot-account.js` |
| `RATE`, `DURATION` | constant-arrival-rate; дефолты в compose: `10`, `1m` — для локального green см. быстрый старт |
| `PRE_ALLOCATED_VUS`, `MAX_VUS` | Пул VU для read/money |
| `READ_P95_MS`, `WRITE_P95_MS` | Пороги p95 в сценариях (дефолт 500 / 1000 мс) |
| `RUN_ID`, `SCENARIO`, `GIT_SHA` | Метаданные в JSON-отчёте (`lib/report.js`); в `.env` не используйте `$(git …)` — см. [чеклист](#порядок-проведения-серии-тестов-чеклист) |
| `RESULT_FILE` | Путь **в контейнере**, напр. `/app/load-tests/results/read.json` — иначе отчёт только в stdout |

```dotenv
API_TOKEN="97|plainTextSecret"
K6_EMAIL=admin@ledgerpay.test
K6_PASSWORD=StrongPassword123!
TARGET_ACCOUNT_UUID=
HOT_ACCOUNT_UUID=
RATE=3
DURATION=30s
PRE_ALLOCATED_VUS=50
MAX_VUS=200
# RESULT_FILE=/app/load-tests/results/local-read.json
# SCENARIO=local-read
# GIT_SHA=
```

`make perf-*` не передаёт `-e` вручную: достаточно заполнить корневой `.env`.

---

## Зависимости

- k6 (рекомендуется сервис в Docker Compose, profile `performance`)
- Laravel (Sail)
- PostgreSQL, Redis, Horizon
- Prometheus, Grafana, OpenTelemetry, Jaeger — опционально: `./vendor/bin/sail --profile observability up -d`

---

## Подготовка

Запустите приложение:

```bash
./vendor/bin/sail up -d
```

Выполните миграции и при необходимости демо-данные:

```bash
./vendor/bin/sail artisan migrate
# или
./vendor/bin/sail artisan migrate:fresh --seed
```

Проверьте Horizon:

```bash
./vendor/bin/sail artisan horizon:status
```

Для сценариев **deposit** и **hot account** запустите воркеры:

```bash
./vendor/bin/sail artisan horizon
```

Проверьте планировщик:

```bash
./vendor/bin/sail artisan schedule:list
```

Проверьте scrape Prometheus и актуальность метрик (`ledgerpay:metrics:refresh`), если включён observability.

Учётные данные — [README: Демо-пользователи](../../README.md#демо-пользователи):

- **`admin@ledgerpay.test`** — backoffice: сценарий **read** (`GET /transactions`, `GET /accounts` — list только для `isBackOffice()`).
- **`alice@ledgerpay.test`** — customer: для текущих k6-сценариев **не подходит** для `api-read.js` (два list-запроса в итерации получат **403** → checks ≈ 33%).
- Для **money / hot** используйте валидный UUID счёта и токен с правами на deposit для выбранного счёта.

---

## Два способа запуска k6

### Docker Compose (рекомендуется)

- Profile **`performance`**, образ `grafana/k6`
- Внутри сети Sail: **`BASE_URL=http://laravel.test:80`** (в контейнере приложение на порту **80**, не 8080)
- `./load-tests` → `/app/load-tests` в контейнере
- Makefile: `make perf-smoke`, `perf-read`, `perf-money`, `perf-hot`

```bash
docker compose --profile performance run --rm k6 run /app/load-tests/k6/smoke.js
```

Дополнительные параметры передаются через `-e`, например `-e API_TOKEN`, `-e RATE`, `-e DURATION`, `-e RESULT_FILE=/app/load-tests/results/read.json`.

### Локальный sanity vs benchmark

| Профиль | `RATE` | `DURATION` | Запуск | Зачем |
|---------|--------|------------|--------|-------|
| Локальный green | 3 | 30s | `make perf-*` + `.env` | Проверка tooling, интервью, IDE |
| Benchmark | 10–20 | 1m–2m | `docker compose … -e` + `RESULT_FILE` | Baseline, регрессии; может не пройти p95 на ноутбуке |

Дефолты в `compose.yaml` (`RATE=10`, `DURATION=1m`) ориентированы на эксперимент, не на гарантированный exit 0 на WSL.

### k6 на хосте

Нужен установленный `k6` (`k6 version`). API с машины разработчика:

```bash
BASE_URL=http://localhost:8080
```

Флаги `PERFORMANCE_*` в Laravel применяются к запросам с хоста и из контейнера k6.

---

## Авторизация и тестовые счета

### Bearer-токен (обязательно при `make perf-*` под нагрузкой)

Токен — поле **`access_token`** из `POST /api/v1/auth/login`, формат Sanctum `id|secret`. Не подставляйте случайную hex-строку.

Для **read** и list счетов/транзакций логиньтесь как **backoffice**:

```bash
export API_TOKEN=$(curl -s http://localhost:8080/api/v1/auth/login \
  -H 'Content-Type: application/json' -H 'Accept: application/json' \
  -d '{
    "email": "admin@ledgerpay.test",
    "password": "StrongPassword123!",
    "device_name": "k6"
  }' | jq -r .access_token)
```

Сохраните в корневой `.env` (кавычки обязательны):

```dotenv
API_TOKEN="96|abcdef..."
```

### UUID счёта

С **admin**-токеном:

```bash
export TARGET_ACCOUNT_UUID=$(curl -s http://localhost:8080/api/v1/accounts \
  -H "Authorization: Bearer $API_TOKEN" -H 'Accept: application/json' \
  | jq -r '.data[0].uuid')
```

С customer-токеном list **`/accounts`**, как в `api-read.js`, для backoffice-only `viewAny` **не сработает** — не используйте alice для этого примера.

Для hot-сценария задайте `HOT_ACCOUNT_UUID` (часто тот же или отдельный счёт).

Суммы в сценариях — в **минорных единицах** (ADR-001). По умолчанию: `AMOUNT=1000`, `CURRENCY=USD`; валюта должна совпадать со счётом.

### Экспорт UUID (без создания денег в обход домена)

При `PERFORMANCE_TOOLING_ENABLED=true`:

```bash
./vendor/bin/sail artisan performance:export-fixtures \
  --customer-id=1 \
  --limit=100 \
  --output=accounts.json
```

`--customer-id` — числовой `customers.id`. Файл: `load-tests/fixtures/accounts.json` (не коммитить).

Текущие сценарии k6 **не читают** `fixtures/*.json` — используют `TARGET_ACCOUNT_UUID` / `HOT_ACCOUNT_UUID` из env. Fixtures нужны для подготовки данных и будущих сценариев.

### Логин из k6 (fallback)

Если `API_TOKEN` пуст, k6 вызывает `POST /auth/login` (кэш на VU, см. `load-tests/k6/lib/auth.js`). Под постоянным `RATE` быстро срабатывает **`throttle:auth`** (~10/min) — для read/money/hot задавайте **`API_TOKEN` в `.env`**.

---

## Сценарии

| Сценарий | Файл | Auth | Роль / примечание | Смысл |
|----------|------|------|-------------------|--------|
| Smoke | `smoke.js` | нет | — | Health live/ready |
| Read | `api-read.js` | да | **backoffice** (`admin@…`) | `me` + list `transactions` + list `accounts` |
| Money | `money-movement.js` | да | токен + `TARGET_ACCOUNT_UUID` | HTTP-приём deposit |
| Hot account | `hot-account.js` | да | токен + `HOT_ACCOUNT_UUID` | конкурентные deposit на один счёт; высокий смысл при большом `RATE` |

Read и money используют **`constant-arrival-rate`**: env `RATE` — **итерации в секунду**. В одной итерации `api-read` выполняется **три** HTTP-запроса (~3× RPS по HTTP).

---

## Дымовое тестирование (Smoke Test)

**Compose / Makefile:**

```bash
make perf-smoke
```

**С хоста:**

```bash
BASE_URL=http://localhost:8080 k6 run load-tests/k6/smoke.js
```

---

## Нагрузка на операции чтения

**Makefile / локальный `.env` (рекомендуется после быстрого старта):**

```bash
make perf-read
```

**Тяжёлый benchmark (артефакт на диск), Compose:**

```bash
docker compose --profile performance run --rm \
  -e API_TOKEN="$API_TOKEN" \
  -e RATE=20 \
  -e DURATION=2m \
  -e SCENARIO=read-20 \
  -e RESULT_FILE=/app/load-tests/results/read-20.json \
  k6 run /app/load-tests/k6/api-read.js
```

**С хоста:**

```bash
BASE_URL=http://localhost:8080 \
API_TOKEN="$API_TOKEN" \
RATE=20 \
DURATION=2m \
k6 run load-tests/k6/api-read.js
```

---

## Нагрузка на операции по движению денежных средств

Измеряется в первую очередь **приём HTTP** (200/201 и `data.uuid`), а не полное время до завершения в ledger. Полный путь — очередь, метрики, [ADR-003](../architecture/adr-003-async-transaction-processing.md).

**Compose:**

```bash
export RUN_ID="test-$(date +%s)"

docker compose --profile performance run --rm \
  -e API_TOKEN="$API_TOKEN" \
  -e TARGET_ACCOUNT_UUID="$TARGET_ACCOUNT_UUID" \
  -e RUN_ID="$RUN_ID" \
  -e RATE=10 \
  -e DURATION=2m \
  k6 run /app/load-tests/k6/money-movement.js
```

**С хоста:**

```bash
BASE_URL=http://localhost:8080 \
API_TOKEN="$API_TOKEN" \
TARGET_ACCOUNT_UUID="$TARGET_ACCOUNT_UUID" \
RUN_ID="test-001" \
RATE=10 \
DURATION=2m \
k6 run load-tests/k6/money-movement.js
```

---

## Высоконагруженный счёт (Hot Account)

**Compose:**

```bash
docker compose --profile performance run --rm \
  -e API_TOKEN="$API_TOKEN" \
  -e HOT_ACCOUNT_UUID="$HOT_ACCOUNT_UUID" \
  -e RUN_ID="hot-$(date +%s)" \
  -e RATE=20 \
  -e DURATION=2m \
  k6 run /app/load-tests/k6/hot-account.js
```

**С хоста:**

```bash
BASE_URL=http://localhost:8080 \
API_TOKEN="$API_TOKEN" \
HOT_ACCOUNT_UUID="$HOT_ACCOUNT_UUID" \
RUN_ID="hot-001" \
RATE=20 \
DURATION=2m \
k6 run load-tests/k6/hot-account.js
```

---

## Наблюдаемость (Observability)

Измеряйте как минимум следующие показатели:

- Перцентили задержки HTTP-запросов: p50, p95, p99
- Частота HTTP-запросов
- Доля ошибочных HTTP-запросов
- `dropped_iterations` (k6)
- Количество неуспешных транзакций
- Количество задач в очереди, готовых к обработке
- Задержка обработки задач в очереди
- Время ожидания самой старой необработанной записи Outbox
- Время ожидания самой старой необработанной записи Inbox
- Загрузка CPU и блокировки PostgreSQL
- Загрузка CPU и использование памяти Redis
- Трейсы в Jaeger (profile `observability`)

Метрики приложения: `./vendor/bin/sail artisan ledgerpay:metrics:refresh`, затем `GET /metrics` или Grafana.

Разница в количестве строк в моделях чтения не является достоверной метрикой актуальности проекций.

---

## Проверка после нагрузочного тестирования

1. Дождитесь стабилизации состояния очередей (Horizon).
2. Выполните сверку:

```bash
./vendor/bin/sail artisan reconciliation:run
```

При расхождениях команда завершается с кодом **FAILURE**.
3. Проанализируйте неуспешные задачи и транзакции.
4. Проверьте соблюдение бизнес-инвариантов.
5. Изучите планы медленных SQL: [sql-explain.md](sql-explain.md), `performance:explain …`.
6. Сравните результаты с предыдущим baseline — [benchmark-template.md](benchmark-template.md).
7. Пройдите [checklist.md](checklist.md).

---

## Результаты

Сохраняйте итоги k6 в каталоге `load-tests/results/` (в git только `.gitkeep`).

По умолчанию `make perf-*` и `RESULT_FILE=` в compose **не создают** файлы: k6 печатает JSON в **stdout** (`load-tests/k6/lib/report.js`).

Чтобы записать отчёт в репозиторий (каталог в `.gitignore`):

```bash
RESULT_FILE=/app/load-tests/results/read-rate3.json \
SCENARIO=read-rate3 \
GIT_SHA="$(git rev-parse --short HEAD)" \
make perf-read
```

или в `.env`: `RESULT_FILE=/app/load-tests/results/local-read.json` (и задайте `GIT_SHA` **без** `$(…)` — см. [чеклист](#порядок-проведения-серии-тестов-чеклист)).

Каталог `load-tests/fixtures/` заполняется только командой `performance:export-fixtures`, не прогоном k6.

Не коммитьте учётные данные, токены и персональные данные.

Зафиксируйте:

- SHA-хеш Git-коммита (`GIT_SHA` в k6 или вручную)
- Версии PHP, Laravel, PostgreSQL, Redis
- Количество воркеров Horizon
- Размер набора данных
- `RATE`, `DURATION`, сценарий
- Достигнутую пропускную способность, p95/p99, долю ошибок
- Время восстановления после нагрузки

Проверка конфигурации сценария без прогона:

```bash
docker compose --profile performance run --rm k6 inspect /app/load-tests/k6/smoke.js
```

---

## Docker Compose (справка)

Сервис `k6` в `compose.yaml`:

- `profiles: [performance]`
- `BASE_URL: "http://laravel.test:80"`
- volume: `./load-tests:/app/load-tests`

Проверка образа:

```bash
docker compose --profile performance run --rm k6 version
```

---

## Связанные материалы

- [README: нагрузочное тестирование](../../README.md)
- [Индекс документации](../index.md)