# Локальный baseline нагрузочных сценариев LedgerPay

## Эксперимент

| Поле | Значение |
|------|----------|
| Дата | 2026-11-27 |
| Окружение | Docker Sail (WSL2), profile `performance`, target `http://laravel.test:80` |
| Git-коммит | `b6ed137` |
| Сценарии | `local-read-baseline`, `local-deposit`, `local-hot` |
| Артефакты (локально) | `load-tests/results/local-read-baseline.json`, `local-deposit.json`, `local-hot.json` |

Цель серии — воспроизводимый **локальный sanity**: постоянная интенсивность (constant-arrival-rate), слабая нагрузка, проверка порогов k6 и **reconciliation** после write-сценариев. Это не стресс-тест production-уровня.

Детали по одному сценарию: [read](local-read-baseline-2026-11-27.md), [deposit](local-deposit-2026-11-27.md), [hot](local-hot-2026-11-27.md).

## Инфраструктура

| Параметр | Значение |
|----------|----------|
| Приложение | Laravel Sail (`laravel.test`) |
| Воркеры | Horizon (обязателен для deposit / hot) |
| Performance-флаги | `PERFORMANCE_TOOLING_ENABLED=true`, `PERFORMANCE_RELAXED_RATE_LIMITS=true` |

Версии PHP / PostgreSQL / Redis в этом прогоне отдельно не снимались — при публикации можно дополнить из `sail php -v`, `sail psql --version`.

## Набор данных

Стандартный seed (демо-клиенты и счета). Для read — токен **backoffice** (list transactions/accounts). Для money/hot — UUID целевого счёта в env (`TARGET_ACCOUNT_UUID`, `HOT_ACCOUNT_UUID`); hot использует **тот же счёт**, что и money (конкуренция на одном `account_id`). Альтернатива ручному `curl /accounts`: `performance:export-fixtures --customer-id=1` → `load-tests/fixtures/accounts.json`.

## Конфигурация нагрузки (общая)

| Параметр | Значение |
|----------|----------|
| Executor | `constant-arrival-rate` |
| `RATE` | 3 итерации/с |
| `DURATION` | 30s |
| Ожидаемые итерации | ~91 на сценарий |
| HTTP RPS (ориентир) | read: ~9 HTTP/s (3 GET на итерацию); money/hot: ~3 HTTP/s (1 POST на итерацию) |

Отдельный **стресс hot** (скрипт по умолчанию 20 iter/s, 1m) в этой серии **не** выполнялся.

---

## Результаты по сценариям

### 1. Read API (`api-read.js`)

| Метрика | Значение |
|---------|----------|
| Итерации | 91 (~2.97/s) |
| HTTP-запросы | 273 (~8.9/s) |
| Checks | 273/273 |
| `http_req_failed` / `business_errors` | 0 |
| `dropped_iterations` | 0 |
| p95 `http_req_duration{workload:read}` | ~193 ms (пороги p95&lt;500, p99&lt;1500 — ок) |
| p95 `iteration_duration` | ~603 ms (3× GET за итерацию) |

### 2. Money — приём deposit (`money-movement.js`)

| Метрика | Значение |
|---------|----------|
| Итерации / HTTP | 91 (~3.01/s) |
| Checks | 91/91 |
| `acceptance_errors` | 0 (порог rate&lt;0.01 — ок) |
| `dropped_iterations` | 0 |
| p95 `http_req_duration{workload:money}` | ~274 ms (p95&lt;1000 — ок) |

Сценарий измеряет **HTTP-приём** (200/201 + `data.uuid`), не полный путь до проводки в ledger.

### 3. Hot account (`hot-account.js`)

| Метрика | Значение |
|---------|----------|
| Итерации / HTTP | 91 (~3.01/s) |
| Checks | 91/91 |
| `hot_account_errors` | 0 (порог rate&lt;0.02 — ок) |
| `dropped_iterations` | 0 |
| p95 `http_req_duration` | ~416 ms |

По сравнению с money p95 выше на том же `RATE` — ожидаемо при серии deposit на **один** счёт (очередь, блокировки, обработка).

### Сводная таблица (p95 HTTP)

| Сценарий | p95, ms | Ошибки k6 |
|----------|---------|-----------|
| Read | ~193 | 0 |
| Money | ~274 | 0 |
| Hot | ~416 | 0 |

Системные метрики (CPU PG/Redis, глубина очередей, outbox/inbox) в этой серии **не** фиксировались — см. [benchmark-template.md](../benchmark-template.md) для полного отчёта.

---

## Проверка корректности

После прогонов:

```bash
./vendor/bin/sail artisan ledgerpay:metrics:refresh
./vendor/bin/sail artisan reconciliation:run
```

**Результат:** сверка завершена — **совпадает: 7, расхождение: 0**.

Idempotency-ключи money/hot (`k6-{RUN_ID}-…`, `hot-{RUN_ID}-…`) не привели к расхождению балансов и ledger в рамках сверки.

---

## Подготовка данных и post-load профилирование

После k6 и reconciliation выполнены Artisan-команды performance-tooling.

### Экспорт fixtures

```bash
./vendor/bin/sail artisan performance:export-fixtures \
  --customer-id=1 --limit=10 --output=accounts.json
```

| Результат | Значение |
|-----------|----------|
| Файл | `load-tests/fixtures/accounts.json` (локально, не в git) |
| Экспортировано UUID | **3** (у `customer_id=1` в seed меньше счетов, чем `--limit=10`) |
| Назначение | Подготовка UUID для k6; текущие сценарии читают `TARGET_ACCOUNT_UUID` / `HOT_ACCOUNT_UUID` из env, не JSON |

### SQL EXPLAIN (whitelist, read-only)

Снято **после** write-нагрузки (~182 HTTP deposit), когда в БД уже есть история транзакций и проекций.

| Имя запроса | План (кратко) | Execution |
|-------------|---------------|-----------|
| `transactions-latest` | Index Scan `transactions_id_desc_idx`, LIMIT 50 | ~2.7 ms |
| `transaction-summary-read-model` | Seq Scan + Sort (top-N heapsort) на ~381 строке | ~3.4 ms |
| `ledger-by-account` | Seq Scan `ledger_entries` + filter по account из подзапроса (~3 строки) | ~1.0 ms |

Команды:

```bash
make perf-explain   # transactions-latest
./vendor/bin/sail artisan performance:explain transaction-summary-read-model
./vendor/bin/sail artisan performance:explain ledger-by-account
```

**Интерпретация (локальный объём данных):**

- API-список транзакций (`transactions-latest`) использует **целевой индекс** под `ORDER BY id DESC` — согласуется с cursor pagination (ADR-012).
- Read model `transaction_summary_read_models` на **сотнях строк** — типичный **Seq Scan + Sort**; на малой таблице это нормально, на большом dataset план стоит переснять (volume seed / отдельный индекс под сортировку).
- `ledger-by-account` в whitelist привязан к «последнему по id счёту», не к hot-счёту из k6; при росте ledger по одному счёту имеет смысл повторить EXPLAIN с явным `account_id`.

EXPLAIN выполняется в **READ ONLY** транзакции с `statement_timeout` из `config/performance.php` ([sql-explain.md](../sql-explain.md)).

---

## Узкое место

На локальной интенсивности **3 iter/s** узкое место **не** локализовывалось. Наблюдение: hot &gt; money по p95 при том же `RATE` — намёк на стоимость сериализации на одном счёте; подтверждение потребует прогона hot с высоким `RATE` и снимков Horizon/БД.

**SQL (post-load):** HTTP hot-path не упёрся в planner на малых таблицах; индекс на `transactions` подтверждён. Потенциальный кандидат при масштабировании — **сортировка списков read models**, сейчас Seq Scan на ~400 строках (~3.4 ms). Узкое место hot-счёта по HTTP (p95 ~416 ms vs ~274 ms) на 3 rps **не детализировалось** планами SQL — нужен hot @ высоком RATE и EXPLAIN по ledger конкретного счёта.

---

## Заключение

**Результат:** k6 (read/money/hot) — пороги без ошибок; reconciliation **7/0**; performance-tooling (`export-fixtures`, `performance:explain`) отработал на post-load снимке. Закрыт полный цикл для локального sanity, кроме системных метрик (CPU, queue depth, Grafana).

**Следующий шаг (по желанию):** hot @ `RATE=20`, `DURATION=1m`; снимки Grafana/Jaeger; заполнение системных метрик по шаблону; фиксация версий PHP/PostgreSQL; `performance:explain outbox-pending` / `inbox-pending`; EXPLAIN ledger по `account_id` hot-счёта; k6-сценарий, читающий `fixtures/accounts.json` (распределение по счетам).

**Компромиссы:** низкий `RATE` и короткая длительность — устойчивость на слабом железе (WSL), но не представительность пиковой production-нагрузки.
