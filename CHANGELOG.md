# Журнал изменений

Здесь фиксируются заметные изменения LedgerPay.

## [Unreleased]

### Добавлено

- Аккаунт-сегментированные Redis-очереди для `ProcessTransactionJob` (`TransactionQueueRouter`, `transactions-account-XX`, env `LEDGERPAY_TRANSACTION_QUEUE_SHARDS`).
- Laravel Horizon: супервизоры для сегментированных очередей обработки транзакций, outbox и default; Makefile-цели `horizon`, `horizon-status`, `horizon-terminate`.
- Диагностика backlog очереди с учётом всех сегмент-очередей ([ADR-011](docs/architecture/adr-011-account-sharded-transaction-queues.md)).
- Feature-тесты `TransactionQueueRoutingTest`.
- Набор тестов конкурентности на PostgreSQL (`tests/Concurrency/`, PHPUnit suite `Concurrency`): параллельные списания, встречные переводы, гонка по ключу идемпотентности, двойная обработка одной транзакции.
- Cursor pagination для API (`GET /transactions`, `GET /accounts/{uuid}/ledger`) и backoffice-листов; `CursorPaginationPayload`, конфиг `ledgerpay.pagination`.
- Индексы под `ORDER BY id DESC` для cursor-пагинации.
- Документ `docs/architecture/partitioning-plan.md`, ADR-012, cutover pipeline (`PartitionCatalog`, `PartitionCutover`, Artisan `partitions:prepare|backfill|validate|swap|cutover|ensure`, scheduler `partitions:ensure`).
- Feature-тест `CursorPaginationTest`.
- Снимки баланса (`account_balance_snapshots`), Artisan `ledger:snapshot-balances`, поэтапная сверка ([ADR-013](docs/architecture/adr-013-balance-snapshots-incremental-reconciliation.md)); feature-тест `BalanceSnapshotsTest`.
- Проекции для чтения: `account_summary_read_models`, `transaction_summary_read_models`, projectors, `ReadModelProjectionService`; web/backoffice-листы читают проекции; Artisan `read-models:rebuild`, scheduler nightly ([ADR-014](docs/architecture/adr-014-read-model-projections.md)); `ReadModelsSeeder`, feature-тест `ReadModelsTest`.
- Операционные метрики Prometheus: пакет `spatie/laravel-prometheus`, эндпоинт `GET /metrics` (токен Bearer), предрасчёт в Redis (`MetricsSnapshot`), Artisan `ledgerpay:metrics:refresh`, scheduler (`onOneServer`), feature-тест `PrometheusMetricsTest` ([ADR-015](docs/architecture/adr-015-prometheus-metrics.md)); пример `deploy/prometheus/prometheus.yml.example`.
- Backoffice: страница операционных метрик из Redis snapshot (`/backoffice/operational-metrics`).
- Observability: Docker Compose profile `observability` (Prometheus + Grafana), provisioning datasource и дашборд `ledgerpay_*`; ссылка Grafana в backoffice (`LEDGERPAY_GRAFANA_URL`).
- OpenTelemetry: W3C `traceparent`, spans для HTTP и queue jobs, `traceparent` в outbox, correlation `trace_id`/`span_id` в audit и structured logs, `X-Trace-Id` в ответах API, Jaeger в profile `observability` ([ADR-016](docs/architecture/adr-016-opentelemetry-tracing.md)); тесты `TracingServiceTest`, `TracingPropagationTest`.
- Семантика сегментов трассировки для создания транзакций: `SpanNames`, `HttpSpanNameResolver` (имя HTTP по шаблону маршрута), дочерние сегменты `ledgerpay.transaction.idempotency|persist|enqueue` в `TransactionService`; единые имена consumer/internal в jobs; unit-тест `HttpSpanNameResolverTest` (дополнение [ADR-016](docs/architecture/adr-016-opentelemetry-tracing.md)).
- Transactional Inbox: таблицы `inbox_messages` / `inbox_ping_receipts`, `InboxReceiverService`, `InboxProcessorService`, `inbox:dispatch-pending`, очередь Horizon `inbox`, webhook `POST /api/v1/integrations/inbox/events`, метрики `ledgerpay_inbox_*`, diagnostics `inbox_backlog`, backoffice `/backoffice/inbox` ([ADR-017](docs/architecture/adr-017-inbox-pattern.md)); тесты `InboxPatternTest`, `InboxWebhookTest`, `BackofficeInboxTest`.
- Нагрузочное тестирование: сценарии k6 (smoke, read API, deposit, hot account), сервис `k6` в Docker Compose (profile `performance`).
- Инструменты performance: `performance:export-fixtures`, `performance:explain` (whitelist SELECT + read-only EXPLAIN ANALYZE), `config/performance.php`, ослабление rate limits в isolated performance-окружении.
- Документация: `docs/performance/*`, раздел в README и `docs/index.md`.

### Изменено

- Документация k6: backoffice-токен для read, локальный `RATE`, `RESULT_FILE` и fixtures в `docs/performance/load-testing.md`, README и `.env.example`.

## [2.0.0] — Portfolio Release

### Добавлено

- Laravel-архитектура в духе DDD (Domain / Application / Http)
- Домен клиентов и счетов
- Хранение денег в минорных единицах (integer)
- Сценарии deposit, withdrawal, transfer
- Блокировки строк PostgreSQL (`lockForUpdate`)
- Неизменяемый реестр (debit/credit)
- Асинхронная обработка транзакций через Redis Queue
- Ключи идемпотентности для движения средств
- API-аутентификация Sanctum
- Веб-сессии (Breeze)
- Policies для счетов и транзакций
- Backoffice (операторская панель)
- Audit log (журнал аудита)
- Outbox pattern (исходящие события)
- Типизированные доменные события
- Отчёты сверки балансов (reconciliation)
- Ошибки API в формате Problem Details (`application/problem+json`, стиль RFC 7807)
- Correlation ID запросов (`X-Request-Id`)
- Rate limiting и security headers
- CHECK constraints и триггеры PostgreSQL
- Версионирование API: `/api/v1`
- Inertia + Vue 3 dashboard
- Health, readiness и диагностика (liveness / readiness)
- Реалистичный demo seed
- OpenAPI и Swagger UI
- CI pipeline
- Quality gates: Pint, PHPStan/Larastan, Rector
- Опциональная публикация outbox-событий в Kafka/Redpanda при `KAFKA_ENABLED=true`

### Примечания

Релиз 2.0.0 оформлен как portfolio backend для собеседований (уровень Senior Backend / Tech Lead). Это не production-релиз платёжной системы.
