# Документация LedgerPay

## Основное

- [README](../README.md)
- [Журнал изменений (CHANGELOG)](../CHANGELOG.md)
- [Политика безопасности](../SECURITY.md)
- [Подробная архитектура](../README_ARCHITECTURE.md)
- [Quality gates (качество кода)](quality.md) — в т.ч. [тесты конкурентности](../README.md#тесты-конкурентности-postgresql)
- [Ручной AI QA и AI-агенты](ai-qa.md) — скрипты, роли, промпты (PhpStorm / Cursor)
- [Версионирование API](api-versioning.md)
- [Оглавление ADR](architecture/README.md)

## Собеседование

- [Сценарий для собеседования](interview/walkthrough.md)

## Релиз

- [Чеклист релиза](release/release-checklist.md)

## Производительность

- [Нагрузочное тестирование](performance/load-testing.md)
- [SQL-профилирование (EXPLAIN)](performance/sql-explain.md)
- [Чеклист performance-прогона](performance/checklist.md)
- [Шаблон отчёта benchmark](performance/benchmark-template.md)
- [Локальный baseline 2026-11-27](performance/reports/local-baseline-2026-11-27.md)

## OpenAPI

- [Спецификация OpenAPI](openapi/ledgerpay.openapi.yaml)

## Архитектурные решения (ADR)

- [ADR-001: Хранение денег в минорных единицах](architecture/adr-001-money-as-minor-units.md)
- [ADR-002: Неизменяемый ledger](architecture/adr-002-immutable-ledger.md)
- [ADR-003: Асинхронная обработка транзакций](architecture/adr-003-async-transaction-processing.md)
- [ADR-004: Ключи идемпотентности](architecture/adr-004-idempotency.md)
- [ADR-005: Усиление целостности на уровне PostgreSQL](architecture/adr-005-database-hardening.md)
- [ADR-006: Outbox (исходящие события)](architecture/adr-006-outbox-pattern.md)
- [ADR-007: Сверка балансов и реестра](architecture/adr-007-reconciliation.md)
- [ADR-008: Ограничение частоты запросов (rate limiting) и защита от злоупотреблений](architecture/adr-008-rate-limiting-abuse-protection.md)
- [ADR-009: Типизированные доменные события](architecture/adr-009-typed-domain-events.md)
- [ADR-010: Состояние, готовность и диагностика](architecture/adr-010-health-readiness-diagnostics.md)
- [ADR-011: Account-sharded transaction queues (Аккаунт-сегментированные очереди транзакций) и Horizon](architecture/adr-011-account-sharded-transaction-queues.md)
- [ADR-012: Cursor pagination и партиционирование](./architecture/adr-012-cursor-pagination-partitioning.md)
- [ADR-013: Снимки баланса и поэтапная сверка](architecture/adr-013-balance-snapshots-incremental-reconciliation.md)
- [ADR-014: Проекции для чтения (read models)](architecture/adr-014-read-model-projections.md)
- [План партиционирования и cutover CLI](./architecture/partitioning-plan.md)
- [ADR-015: Операционные метрики Prometheus](architecture/adr-015-prometheus-metrics.md)
- [ADR-016: OpenTelemetry tracing](architecture/adr-016-opentelemetry-tracing.md)
- [ADR-017: Транзакционный inbox (входящие события)](architecture/adr-017-inbox-pattern.md)
