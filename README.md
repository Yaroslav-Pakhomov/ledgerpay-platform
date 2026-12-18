# LedgerPay

![CI](https://github.com/Yaroslav-Pakhomov/ledgerpay-platform/actions/workflows/ci.yml/badge.svg)

**Fintech backend / portfolio-проект на Laravel**

LedgerPay — backend-система для работы с клиентами, счетами и денежными операциями.

Проект сфокусирован не только на CRUD, а на backend-задачах, характерных для финансовых систем:

* идемпотентность денежных операций;
* транзакционная целостность;
* конкурентный доступ к балансам;
* асинхронная обработка;
* неизменяемый реестр (ledger);
* аудит (audit log);
* API-контракты;
* автоматическое тестирование и статический анализ.

> LedgerPay — учебный проект для портфолио, а не боевая платёжная система.

> Его цель — демонстрация инженерных подходов к проектированию backend-систем.

## Документация

- [Индекс документации](docs/index.md)
- [Журнал изменений (CHANGELOG)](CHANGELOG.md)
- [Политика безопасности](SECURITY.md)
- [Сценарий для собеседования](docs/interview/walkthrough.md)
- [Чеклист релиза](docs/release/release-checklist.md)
- [Архитектурные решения (ADR)](docs/index.md#архитектурные-решения-adr)
- [Подробная архитектура](README_ARCHITECTURE.md)
- [Спецификация OpenAPI](docs/openapi/ledgerpay.openapi.yaml)
- [Ручной AI QA и AI-агенты](docs/ai-qa.md) — локальные скрипты, read-only review (PhpStorm / Cursor); см. [AGENTS.md](AGENTS.md)

---

## Содержание

* [Документация](#документация)
* [Стек технологий](#стек-технологий)
* [Основные возможности](#основные-возможности)
* [Архитектура](#архитектура)
* [Финансовая согласованность](#финансовая-согласованность)
* [Асинхронная обработка](#асинхронная-обработка)
* [Ledger и аудит](#бухгалтерский-учёт-ledger-и-аудит)
* [Аутентификация и авторизация](#аутентификация-и-авторизация)
* [REST API](#rest-api)
* [Ошибки API и наблюдаемость](#ошибки-api-и-наблюдаемость)
* [Тестирование и качество кода](#тестирование-и-качество-кода)
* [Непрерывная интеграция (CI)](#непрерывная-интеграция-ci)
* [Локальная разработка](#локальная-разработка)
* [Демо-пользователи](#демо-пользователи)
* [Демо-данные](#демо-данные)
* [Состояние и готовность](#состояние-и-готовность)
* [Инженерные решения](#инженерные-решения)
* [Возможные следующие шаги](#возможные-следующие-шаги)
* [Ссылки на документы](#ссылки-на-документы)
* [Цель проекта](#цель-проекта)
* [Нагрузочное тестирование и SQL-профилирование](#нагрузочное-тестирование-и-sql-профилирование)

---

## Стек технологий

### Backend

* PHP 8.5+
* Laravel 13
* Laravel Sanctum
* PostgreSQL
* Redis Queue

### Frontend / Backoffice

* Vue 3
* Inertia.js
* TailwindCSS

#### Frontend dashboard

Панель управления Inertia/Vue включает в себя:

- повторно используемые компоненты пользовательского интерфейса ("StatusBadge", "MoneyAmount", "EmptyState", "PageHeader", "Разбивка на страницы")
- автоматическое обновление транзакций во время ожидания заданий в очереди ("useAutoRefresh")
- Разбивка на страницы Laravel в транзакциях панели мониторинга и бухгалтерской книге
- пустые состояния вместо пустых таблиц
- мониторинг в бэкофисе (транзакции, аудит, исходящие сообщения, сверка)

Веб-страницы инерции используют "App\Http\Resources\Account\AccountResource" и "Transaction\TransactionResource"; REST API использует `Account\Api\*` и `Transaction\Api\*`.

### Quality & Infrastructure

* Docker / Laravel Sail
* PHPUnit (Unit, Feature, Concurrency)
* PHPStan / Larastan
* Rector
* Laravel Pint
* GitHub Actions
* OpenAPI / Swagger

---

## Основные возможности

Система поддерживает:

* регистрацию и аутентификацию пользователей;
* клиентов;
* счета;
* пополнение счёта;
* вывод средств;
* переводы между счетами;
* просмотр баланса;
* историю транзакций;
* неизменяемый бух. учёт (immutable ledger);
* аудит (audit log);
* исходящие события по транзакциям (transactional outbox);
* сверку балансов счетов с реестром проводок (reconciliation);
* административный backoffice.

Основные операции движения денег:

```text
пополнение (deposit)
снятие (withdraw)
перевод (transfer)
```

---

## Архитектура

Код разделён на основные слои:

```text
app/
├── Domain/
│   ├── Account/
│   ├── Audit/
│   ├── Customer/
│   ├── Ledger/
│   ├── Outbox/
│   ├── Reconciliation/
│   ├── Shared/
│   └── Transaction/
│
├── Application/
│   ├── Account/
│   ├── Audit/
│   ├── Auth/
│   ├── Customer/
│   ├── Outbox/
│   ├── Reconciliation/
│   └── Transaction/
│
├── Http/
│   ├── Controllers/
│   ├── Middleware/
│   ├── Requests/
│   └── Resources/
│
└── Support/
```

### Основной поток write-операции

```text
HTTP Request
    ↓
Form Request
    ↓
DTO
    ↓
Application Service
    ↓
Domain
    ↓
Database Transaction
    ↓
Queue Job
    ↓
Transaction Processor
    ↓
Account Balance + Ledger + Audit
```

Основные принципы:

* Domain-слой не зависит от HTTP;
* HTTP-контроллеры используются как transport layer;
* validation отделена от бизнес-логики;
* данные передаются через typed DTO;
* бизнес-операции выполняются через Application Services;
* критичные изменения данных выполняются внутри DB transactions.

Подробное описание архитектуры:

[README_ARCHITECTURE.md](./README_ARCHITECTURE.md)

---

## Финансовая согласованность

### Денежное представление (Money Representation)

Денежные значения хранятся в **minor units**.

Например:

```text
100.50 RUB → 10050
```

Это позволяет не использовать `float` для финансовых расчётов и избегать ошибок двоичного округления.

---

### Идемпотентность (Idempotency)

Операции движения денег требуют HTTP-заголовок:

```http
Idempotency-Key
```

Он используется для:

* защиты от повторного создания одной операции;
* безопасного повтора (retry) со стороны клиента;
* предотвращения повторной постановки одной операции в очередь.

Например, если клиент повторит запрос из-за прерывания сети с тем же:

```http
Idempotency-Key: transfer-123
```

новая финансовая операция создаваться не должна.

На уровне БД используется ограничение по уникальности (unique constraint) для `idempotency_key`.

При создании задаётся срок действия ключа (`idempotency_expires_at`, TTL — `LEDGERPAY_IDEMPOTENCY_TTL_HOURS`, по умолчанию 24 ч). Для завершённых транзакций истёкшие ключи очищает команда `idempotency:prune-expired` (планировщик запускает её ежедневно). Подробнее: [ADR-004](./docs/architecture/adr-004-idempotency.md).

Первое создание — **HTTP 201**, idempotent replay — **200**.

Упрощённая схема:

```text
Request
   ↓
Idempotency-Key
   ↓
Existing transaction?
   ├── Yes → return existing transaction
   └── No  → create transaction
```

---

### Контроль конкурентности (Concurrency Control)

Обработка денежных операций выполняется внутри транзакций с базой данных (database transaction).

Для защиты от конкурентного изменения балансов используются «пессимистические блокировки строк» (pessimistic row locks):

```php
lockForUpdate()
```

При переводе между счетами блокируются оба счёта.

```text
Account A
    ↓ lock

Account B
    ↓ lock

Validate balances
    ↓

Debit / Credit
```

Счета блокируются в стабильном порядке по ID.

Это снижает вероятность взаимной блокировки (deadlock) при конкурентных переводах:

```text
Request 1: Account A → Account B
Request 2: Account B → Account A
```

Основным механизмом обеспечения консистентности являются ограничения и блокировки на уровне БД, а не только проверки в PHP-коде.

Автопроверка сценариев гонок — [тесты конкурентности (PostgreSQL)](#тесты-конкурентности-postgresql).

---

## Асинхронная обработка

HTTP цикл "запрос-ответ" (request-response cycle) отделён от фактического выполнения денежной операции.

При создании операции сначала сохраняется транзакция в состоянии "В ожидании":

```text
Pending
```

После этого отправляется (dispatch):

```text
ProcessTransactionJob
```

в Redis Queue.

### HTTP flow

```text
POST /api/v1/transactions/transfer
        ↓
Validate request
        ↓
Check Idempotency-Key
        ↓
Create Pending transaction
        ↓
Dispatch ProcessTransactionJob → shard queue (TransactionQueueRouter)
        ↓
Return HTTP response
```

### Worker flow

```text
ProcessTransactionJob
        ↓
Start DB transaction
        ↓
Lock transaction
        ↓
Lock account(s)
        ↓
Validate domain rules
        ↓
Debit / Credit
        ↓
Write ledger entries
        ↓
Completed
        ↓
Write outbox
        ↓
Write audit event
```

Состояния транзакции:

```text
Pending
   ↓
Processing
   ↓
Completed
```

При ошибке:

```text
Pending
   ↓
Processing
   ↓
Failed
```

Такой подход уменьшает объём тяжёлой работы внутри HTTP-запроса и позволяет независимо обрабатывать финансовые операции worker-процессами.

---

## Бухгалтерский учёт (Ledger) и аудит

### Неизменяемость бух. учёт (Immutable Ledger)

Каждое фактическое движение денег фиксируется отдельной записью в ledger.

`LedgerEntry` используется как append-only модель.

После создания записи запрещены:

* update;
* delete.

Ledger хранит:

* счёт;
* связанную транзакцию;
* направление движения;
* сумму;
* баланс после операции.

Для перевода создаются две записи:

```text
Source Account
    ↓
Debit Ledger Entry

Target Account
    ↓
Credit Ledger Entry
```

Баланс счёта представляет текущее состояние.

Ledger представляет историю движения средств.

---

### Аудит (Audit Log)

Отдельный append-only `AuditLog` используется для фиксации действий приложения и пользователей.

В audit могут записываться:

* события аутентификации;
* создание счетов;
* результаты обработки транзакций;
* административные действия;
* ID запроса.

Audit-записи также не должны изменяться или удаляться через модель после создания.

---

## Аутентификация и авторизация

REST API использует Laravel Sanctum.

Поддерживаются:

```text
POST /api/v1/auth/register
POST /api/v1/auth/login
GET  /api/v1/auth/me
POST /api/v1/auth/logout
```

После успешной аутентификации клиент работает с API через Bearer token.

Доступ к бизнес-ресурсам контролируется через Laravel Policies.

Клиент может работать только с доступными ему ресурсами, тогда как backoffice имеет расширенные права.

---

## REST API

### Аутентификации (Authentication)

```text
POST   /api/v1/auth/register
POST   /api/v1/auth/login
GET    /api/v1/auth/me
POST   /api/v1/auth/logout
```
Legacy `POST /api/auth/*` по-прежнему работает, но deprecated (см. [API versioning](./docs/api-versioning.md)).

### Клиенты (Customers)

```text
GET    /api/v1/customers
POST   /api/v1/customers
GET    /api/v1/customers/{uuid}
```

### Счета (Accounts)

```text
GET    /api/v1/accounts
POST   /api/v1/accounts
GET    /api/v1/accounts/{uuid}
GET    /api/v1/accounts/{uuid}/balance
GET    /api/v1/accounts/{uuid}/ledger
```

### Транзакции (Transactions)

```text
GET    /api/v1/transactions
POST   /api/v1/transactions/deposit
POST   /api/v1/transactions/withdraw
POST   /api/v1/transactions/transfer
POST   /api/v1/transactions/{uuid}/retry
GET    /api/v1/transactions/{uuid}
```

Полный API-контракт описан в OpenAPI specification:

[ledgerpay.openapi.yaml](./docs/openapi/ledgerpay.openapi.yaml)

---

### Пример запроса (Example Request)

Получение Bearer token:

```text
POST /api/v1/auth/login
```

После авторизации можно выполнить денежную операцию.

Пример пополнение (deposit):

```bash
curl -X POST http://localhost/api/v1/transactions/deposit \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer <token>" \
  -H "Idempotency-Key: deposit-demo-001" \
  -d '{
    "target_account_uuid": "<uuid>",
    "amount": 100000,
    "currency": "RUB"
  }'
```

### API версионирование (versioning)

Стабильный контракт: **`/api/v1/*`**.

Legacy **`/api/*`** (без `v1`) — временные aliases с заголовками deprecation (`Deprecation`, `Sunset`, `Link`).

Подробнее: [docs/api-versioning.md](./docs/api-versioning.md).

---

## Ошибки API и наблюдаемость

API использует структуру ошибок в стиле **Problem Details**.

Для корреляции HTTP-запросов используется:

```http
X-Request-Id
```

Request ID:

* принимается от клиента или генерируется приложением;
* возвращается клиенту в HTTP response;
* используется в логировании;
* связывается с аудит событиями (audit events).

Это позволяет связать:

```text
HTTP Request
    ↓
Application Logs
    ↓
Audit Event
```

по одному идентификатору запроса.

---

## Тестирование и качество кода

### Feature Tests

Проект содержит Feature Tests для проверки основных контрактов системы.

Проверяются, в частности:

**Безопасность и доступ:**

* аутентификация (authentication);
* авторизация (authorization).

**Основные сущности:**

* счета (accounts);
* клиенты (customers).

**Транзакции и целостность данных:**

* создание транзакций (transaction creation);
* валидация (validation);
* идемпотентность (idempotency);
* неизменяемость реестра операций (ledger immutability);
* ограничения PostgreSQL (CHECK, триггеры) — `DatabaseHardeningTest`.

**Асинхронная обработка:**

* асинхронная обработка (asynchronous processing).

**Аудит и трассировка:**

* журнал аудита (audit log);
* идентификатор запроса (`X-Request-Id`).

**API:**

* обработка ошибок API (API error handling);
* документация API (API documentation).

Запуск тестов:

```bash
./vendor/bin/sail artisan test
```

### Тесты конкурентности (PostgreSQL)

Отдельный набор тестов проверяет гонки данных в **нескольких PHP-процессах** (`Illuminate\Support\Facades\Concurrency`). Покрываются параллельные списания, встречные переводы, гонки по ключу идемпотентности и повторная обработка одной транзакции в статусе `Pending`.

Фикстуры коммитятся в БД (`$connectionsToTransact = []`), иначе дочерние процессы не видят данные PHPUnit-транзакции. HTTP и нагрузочное тестирование в этот набор не входят.

* Каталог: `tests/Concurrency/`
* Требуется **PostgreSQL** (`DB_CONNECTION=pgsql`); при использовании SQLite тесты пропускаются.
* В CI (GitHub Actions) этот набор выполняется вместе с остальными тестами через `php artisan test`.

```bash
./vendor/bin/sail artisan test --testsuite=Concurrency
./vendor/bin/sail artisan test --group=concurrency
```


---

### PHPStan / Larastan

Статический анализ (level 6):

```bash
composer stan          # alias: composer phpstan
make stan
```

---

### Laravel Pint

```bash
composer pint          # fix dirty files
composer pint:test     # check all (CI)
make pint-test
```

---

### Rector

```bash
composer rector:test   # dry-run (CI)
composer rector        # apply locally
make rector-test
```

---

### Full Quality Check

```bash
composer quality       # pint (fix dirty) + stan + rector + test --coverage
composer ci            # pint --test + stan + rector + test (CI gate)
make ci                # Sail: lint + test + frontend build
```

Подробнее: [docs/quality.md](./docs/quality.md).

### Ручной AI QA (опционально)

В WSL из корня репозитория запустите `./scripts/ai-qa/run-review.sh` (сбор diff и контекста без проверок quality), `./scripts/ai-qa/run-qa.sh` (контекст и затем `quality:ci` + сборка фронта через Sail) или отдельно `./scripts/ai-qa/run-quality.sh`. 

Локальные проверки без ИИ можно также гнать через `composer ci` / `make ci`. Артефакты в `.ai-qa/reports/` (`LATEST_*`) передайте ИИ-ассистенту вместе с `AGENTS.md`. 

Автозапуска и Git hooks нет. Режимы и роли — ниже; все QA-сценарии с ассистентом — **только анализ**, без правок кода.

**Режимы запуска** (`./scripts/ai-qa/`, WSL, корень репозитория):

| Режим | Скрипт | Свойства |
|-------|--------|----------|
| Только проверки качества | `./scripts/ai-qa/run-quality.sh` | Sail: `quality:ci` и `npm run build`; пишет `LATEST_QUALITY`, без diff |
| Только контекст для анализа | `./scripts/ai-qa/run-review.sh` | Diff, список файлов, `LATEST_SCOPE` / `LATEST_REVIEW` / `LATEST_REVIEW_DIFF`; ИИ не вызывается |
| Контекст + quality | `./scripts/ai-qa/run-qa.sh` | Сначала как `run-review`, затем `run-quality`; сводка `LATEST_QA` |

**Область по Git** (один вариант на команду): `working` — изменения к `HEAD` и не игнорируемые новые файлы; `range <base>` — от коммита до `HEAD`; `range-to <from> <to>` — между двумя коммитами. Для `range` / `range-to` diff по коммитам, а quality всё равно на **текущем** рабочем дереве.

**Фокус анализа** (не больше одного за запуск): `--all`, `--feature <имя>` (см. `.ai-qa/features.yml`), `--controller <путь>`, `--endpoint "МЕТОД /путь>"`, `--request-file <файл>`. Задаёт тему для ассистента, не запрещает смотреть зависимости.

**Режим ассистента:** сценарии из **таблицы ролей ниже** — **только чтение** (находки без правок кода и Git). Исправления делаете вы, в отдельной сессии или в обычном режиме разработки, не смешивая с QA-прогоном.

| Роль | Файлы | Назначение |
|------|--------|------------|
| Ревью кода | `.ai-qa/agents/code-reviewer.md`, `.ai-qa/prompts/review.md` | Дефекты, риски, регрессии в diff |
| QA-инженер | `.ai-qa/agents/qa-engineer.md`, `.ai-qa/prompts/qa.md` | Сценарии, границы, покрытие, требования |
| Безопасность | `.ai-qa/agents/security-reviewer.md`, `.ai-qa/prompts/security.md` | Доступ, валидация, утечки, гонки |
| Архитектура | `.ai-qa/agents/architecture-reviewer.md`, `.ai-qa/prompts/architecture.md` | Границы модулей, зависимости, транзакции, асинхронная обработка |

Подробно: скрипты, области `--feature`, промпты для PhpStorm и Cursor — [docs/ai-qa.md](./docs/ai-qa.md). Общие правила — [AGENTS.md](./AGENTS.md).

---

## Непрерывная интеграция (CI)

GitHub Actions запускается для push и pull request в `develop`, `master`, `feature/**`.

Последовательность этапов включает:

```text
Composer + npm ci
        ↓
Laravel (.env, key, migrate --force)
        ↓
Frontend build (npm run build)
        ↓
Laravel Pint (--test)
        ↓
PHPStan
        ↓
Rector dry-run
        ↓
PHPUnit (Unit + Feature + Concurrency)
```

Таким образом изменения автоматически проверяются на:

* корректность тестов;
* статический анализ;
* code style;
* соответствие refactoring rules;
* возможность сборки frontend.

---

## Локальная разработка

### Requirements

Необходимы:

* Docker;
* Docker Compose;
* Composer.

---

### Installation

```bash
git clone https://github.com/Yaroslav-Pakhomov/ledgerpay-platform.git
cd ledgerpay-platform

cp .env.example .env

composer install

./vendor/bin/sail up -d
# Метрики и трейсы (опционально):
./vendor/bin/sail --profile observability up -d
# k6 (отдельно, только для нагрузки):
# docker compose --profile performance run --rm k6 version

./vendor/bin/sail artisan key:generate
./vendor/bin/sail artisan migrate:fresh --seed

./vendor/bin/sail npm install
./vendor/bin/sail npm run build
```

Для frontend development:

```bash
./vendor/bin/sail npm run dev
```

---

### Queue Worker (Horizon)

Транзакции обрабатываются через очередь Redis; обработчиками управляет **Laravel Horizon**.

Запуск:

```bash
./vendor/bin/sail artisan horizon
# или
make worker
make horizon
```

Статус и остановка (деплой конфигурации):

```bash
make horizon-status
make horizon-terminate
```

**Horizon UI:** после web-login как backoffice (`admin@ledgerpay.test`) — [http://localhost/horizon](http://localhost/horizon) (путь: env `HORIZON_PATH`, default `horizon`). Доступ: `User::isBackOffice()`.

Подробнее: [ADR-011](./docs/architecture/adr-011-account-sharded-transaction-queues.md).

Для исходящих сообщений и сверки нужен планировщик:

```bash
./vendor/bin/sail artisan schedule:work
```

Ручной запуск сверки балансов:

```bash
./vendor/bin/sail artisan reconciliation:run
./vendor/bin/sail artisan idempotency:prune-expired
```

---

### Account-sharded transaction queues

`TransactionQueueRouter` направляет `ProcessTransactionJob` в shard-очереди по **routing account**:

| Операция | Routing account |
|----------|-----------------|
| Deposit | `target_account_id` |
| Withdrawal / transfer | `source_account_id` |

Имена очередей (при 16 shards по умолчанию):

```text
transactions-account-00
transactions-account-01
...
transactions-account-15
```

Shard: `account_id % LEDGERPAY_TRANSACTION_QUEUE_SHARDS` (см. `.env.example`). При смене числа shards (сегментов) обновите список очередей в `config/horizon.php`.

Один маршрут аккаунта → один shard → FIFO внутри очереди; разные аккаунты → параллельная обработка. Консистентность баланса по-прежнему обеспечивает `lockForUpdate` в `TransactionProcessorService`, а не только очередь.

---

### Курсорная пагинация

Для списков с большим объёмом данных используется **курсорная пагинация** вместо пагинации со смещением.

Таблицы: транзакции, проводки реестра, журнал аудита, исходящие сообщения и отчёты сверки.

Параметры запроса API: `cursor`, `limit` (см. `LEDGERPAY_DEFAULT_CURSOR_LIMIT`, `LEDGERPAY_MAX_CURSOR_LIMIT`).

### Стратегия партиционирования

Таблицы, в которые данные только добавляются, переводятся на **партиционирование по диапазонам** PostgreSQL по `created_at` через теневую таблицу (`{table}_partitioned` → стадия `swap`).

Подготовка и сверка:

```bash
./vendor/bin/sail artisan partitions:cutover ledger_entries --from=2026-05 --months=12
```

Переключение выполняется в окно обслуживания после остановки всех источников записи, включая Horizon и планировщик:

```bash
./vendor/bin/sail artisan down --retry=60
./vendor/bin/sail artisan horizon:pause
# остановить schedule:work или временно отключить cron/CronJob schedule:run
# дождаться завершения активных jobs
./vendor/bin/sail artisan partitions:swap ledger_entries --confirm-writes-stopped
./vendor/bin/sail artisan partitions:ensure ledger_entries --months=2
./vendor/bin/sail artisan horizon:continue
./vendor/bin/sail artisan up
```

`sail up -d` запускает Docker-контейнеры; `sail artisan up` только выключает режим обслуживания Laravel. Полный порядок действий, варианты остановки обработчиков в боевом окружении и откат описаны в эксплуатационной инструкции.

Таблицы: `ledger_entries`, `audit_logs`, `outbox_messages`, `reconciliation_reports`.

Подробнее: [partitioning-plan.md](./docs/architecture/partitioning-plan.md), [ADR-012](./docs/architecture/adr-012-cursor-pagination-partitioning.md).

---

### Run Tests

```bash
./vendor/bin/sail artisan test
```

---

### Swagger / OpenAPI

Для локальной разработки:

```env
API_DOCS_ENABLED=true
```

Swagger UI:

http://localhost/api/docs

В боевом окружении документацию API рекомендуется отключать:

```env
API_DOCS_ENABLED=false
```

---

## Демо-пользователи

Бэк-офис:

```text
admin@ledgerpay.test
StrongPassword123!
```

Клиенты:

```text
alice@ledgerpay.test
StrongPassword123!

bob@ledgerpay.test
StrongPassword123!

finance@acme.test
StrongPassword123!
```

Заблокированный demo-клиент:

```text
blocked@ledgerpay.test
StrongPassword123!
```

## Демо-данные

После:

```bash
./vendor/bin/sail artisan migrate:fresh --seed
```

В приложении будут:

- реалистичные пользователи-клиенты;
- активные и заблокированные учётные записи;
- завершённые депозиты, выводы и переводы;
- пример неудачной транзакции;
- записи в бухгалтерской книге (ledger);
- журнал аудита;
- outbox-сообщения;
- отчёты сверки;

---

## Состояние и готовность

**Публичные запросы**

```text
GET /api/v1/health/live
GET /api/v1/health/ready
```

**Страница диагностики бэк-офиса:**

```text
/backoffice/diagnostics
```

**CLI:**

```bash
./vendor/bin/sail artisan diagnostics:run
```

**Проверки готовности:** PostgreSQL, Redis, backlog очереди, backlog outbox, неуспешные транзакции.

**Примечание:** Laravel `GET /up` — минимальная жизнеспособность процесса; `/api/v1/health/ready` — полная готовность LedgerPay.

После `migrate:fresh --seed` aggregate status часто **`warning`** из‑за demo failed-транзакции — это ожидаемо.

---

## Инженерные решения

В проекте осознанно используются следующие решения.

### Minor units instead of float

Денежные значения представлены целыми числами, чтобы избежать ошибок floating-point arithmetic.

### Database transactions

Изменения финансового состояния выполняются атомарно внутри транзакций БД.

### Pessimistic locking

`lockForUpdate()` защищает баланс от конкурентного изменения несколькими worker-процессами.

### Stable lock ordering

Счета блокируются в стабильном порядке, что снижает вероятность deadlock.

### Idempotency keys

Повторный HTTP-запрос не должен приводить к созданию второй денежной операции.

### Async processing

HTTP endpoint создаёт операцию и ставит её в очередь, а фактическая обработка выполняется worker-процессом.

### Immutable ledger

Ledger используется как append-only история реального движения средств.

### Immutable audit log

Audit хранит историю действий приложения и пользователей.

### Инварианты на уровне базы данных (Database-level invariants)

Критичные финансовые инварианты обеспечиваются непосредственно на уровне PostgreSQL:

* неотрицательный баланс счёта (non-negative account balances);
* положительная сумма транзакции (positive transaction amounts);
* корректная структура счетов транзакции для пополнения, списания и перевода (valid transaction account shape for deposit / withdrawal / transfer);
* неизменяемость записей реестра операций (immutable ledger entries) с помощью триггеров базы данных (DB triggers);
* неизменяемость журнала аудита (immutable audit logs) с помощью триггеров базы данных (DB triggers);
* частичные индексы (partial indexes) для мониторинга транзакций со статусами `failed` и `pending`.

Это обеспечивает дополнительный уровень защиты системы даже в случае обхода валидации на уровне приложения (application-level validation).


Подробнее: [ADR-005](./docs/architecture/adr-005-database-hardening.md).

### Шаблон Outbox (Outbox pattern)

LedgerPay записывает доменные события в `outbox_messages` в той же DB-транзакции, что и бизнес-изменение.

События транзакции:

- `transaction.created` — операция заведена (Pending);
- `transaction.completed` — деньги успешно обработаны;
- `transaction.retried` — повторная постановка Failed → Pending (ручной retry);
- `transaction.failed` — терминальный сбой после retry.

Отдельная команда передаёт ожидающие сообщения обработчикам очереди.

Это предотвращает классическую проблему: DB commit успешен, а публикация события — нет.

Подробнее: [ADR-006](./docs/architecture/adr-006-outbox-pattern.md).

### Типизированные доменные события

Изменения жизненного цикла транзакции представлены типизированными доменными событиями
и сохраняются через преобразователь outbox.

Это устраняет разрозненные массивы событий и упрощает эволюцию контрактов.

Подробнее: [ADR-009](./docs/architecture/adr-009-typed-domain-events.md).

### Kafka / Redpanda (local dev)

При `KAFKA_ENABLED=true` outbox-события дополнительно публикуются в Kafka topic.

**Broker + UI:**

```bash
make kafka-up
make kafka-topic
```

**Redpanda Console:** http://localhost:8081

**Проверка работоспособности:**

```bash
make worker
make schedule
# deposit через API
make kafka-consume   # или Console → Topics → ledgerpay.domain-events
```

CI и PHPUnit используют `KAFKA_ENABLED=false`.

### Сверка балансов

LedgerPay периодически сравнивает сохранённые балансы счетов с балансами, восстановленными из неизменяемых проводок реестра.

Это помогает обнаружить порчу данных, операционные ошибки или неожиданные мутации баланса.

Подробнее: [ADR-007](./docs/architecture/adr-007-reconciliation.md).

### Снимки баланса

LedgerPay может сохранять снимки баланса счетов, чтобы ускорить сверку.

Вместо полного пересчёта реестра при каждом запуске сверка опирается на последний снимок и учитывает только новые проводки после него.

Подробнее: [ADR-013](./docs/architecture/adr-013-balance-snapshots-incremental-reconciliation.md).

Планировщик создаёт снимки для партии счетов (`ledger:snapshot-balances --limit=1000`, hourly).
Backoffice: `/backoffice/balance-snapshots`.

```bash
./vendor/bin/sail artisan ledger:snapshot-balances --force
```

### Проекции для чтения (read models)

Списки счетов и операций в личном кабинете и в бэк-офисе читают из таблиц проекций, а не из основных таблиц с соединениями.

Таблицы:

- `account_summary_read_models`
- `transaction_summary_read_models`

Пересборка после миграций или при рассинхроне:

```bash
./vendor/bin/sail artisan read-models:rebuild --truncate
```

Планировщик: `read-models:rebuild --chunk=1000` ежедневно в 03:00.

Подробнее: [ADR-014](./docs/architecture/adr-014-read-model-projections.md).

### Защита от злоупотреблений

LedgerPay использует ограничения скорости для конкретных запросов:

- запросы аутентификации;
- запросы глобального API;
- запросы движения средств;
- тяжелые операции в бэк-офисе.

Заголовки безопасности применяются к API и web responses.

Ключи идемпотентности имеют явное хранение метаданных и могут быть очищены после истечения.

Подробнее: [ADR-008](./docs/architecture/adr-008-rate-limiting-abuse-protection.md).

### Typed DTO

Transport data отделена от бизнес-логики.

### Thin controllers

Контроллеры отвечают за HTTP-level orchestration, а бизнес-операции выполняются Application Services.

### Laravel Policies

Authorization вынесена из контроллеров в отдельный механизм доступа.

### Problem Details

API возвращает структурированные ошибки.

### Correlation IDs

`X-Request-Id` связывает HTTP request, application logs и audit events.

### Static analysis and automated tests

PHPStan, PHPUnit, Pint и Rector используются как часть автоматической проверки качества кода.

---

### Conscious Trade-offs

Проект сознательно не усложнён преждевременно такими подходами, как:

* Event Sourcing;
* полный CQRS (для UI используются отдельные таблицы проекций — [ADR-014](./docs/architecture/adr-014-read-model-projections.md), write-path без изменений);
* Saga;
* отдельный Repository layer для каждой модели.

Эти подходы имеют смысл при соответствующей сложности системы, но не должны использоваться только ради архитектурных паттернов.

Подробное объяснение архитектурных решений и компромиссов:

[README_ARCHITECTURE.md](./README_ARCHITECTURE.md)

---

### Операционные метрики (Prometheus)

LedgerPay отдаёт операционные метрики в формате Prometheus на защищённом эндпоинте.

**Эндпоинт:** `GET /metrics`

**Аутентификация:** токен Bearer (`LEDGERPAY_METRICS_TOKEN`, минимум 32 символа).

**Сбор:** предрасчёт в Redis, команда:

```bash
./vendor/bin/sail artisan ledgerpay:metrics:refresh
```

Планировщик обновляет снимок каждую минуту; Prometheus может опрашивать эндпоинт чаще **без** тяжёлых SQL по «горячим» таблицам.

Примеры имён метрик: `ledgerpay_transactions_pending`, `ledgerpay_outbox_pending`, `ledgerpay_queue_transactions_total_backlog`, `ledgerpay_snapshot_timestamp_seconds`.

Пример конфигурации scrape: `deploy/prometheus/prometheus.yml.example` (локально скопировать в `prometheus.yml`, см. `.gitignore`).

Backoffice: `/backoffice/operational-metrics` — те же значения, что в снимке для `/metrics` (без Bearer).

Подробнее: [ADR-015](./docs/architecture/adr-015-prometheus-metrics.md).

Тесты: `./vendor/bin/sail artisan test --filter='PrometheusMetricsTest|OperationalMetricsBackofficeTest'`

---

#### Локально: Prometheus + Grafana (Sail)

Опциональный profile **`observability`** — scrape приложения и дашборд без изменения кода метрик.

1. Скопировать конфиг scrape (не коммитить локальный файл):

```bash
cp deploy/prometheus/prometheus.yml.example deploy/prometheus/prometheus.yml
```

2. Создать файл `deploy/prometheus/secrets/ledgerpay_metrics_token`: одна строка = значение `LEDGERPAY_METRICS_TOKEN` из `.env` (≥ 32 символов, **без** префикса `Bearer`). См. [`deploy/prometheus/secrets/README.md`](deploy/prometheus/secrets/README.md).

3. Поднять стек и обновить снимок:

```bash
./vendor/bin/sail --profile observability up -d
./vendor/bin/sail artisan ledgerpay:metrics:refresh
```

4. **Prometheus:** `http://127.0.0.1:9090` → Status → Targets → job `ledgerpay` должен быть **UP**.

5. **Grafana:** `http://127.0.0.1:3000` (логин по умолчанию см. `.env.example`: `GRAFANA_ADMIN_*`) → folder **LedgerPay** → дашборд **LedgerPay — операционные метрики**.

6. В `.env` задай **`LEDGERPAY_GRAFANA_URL`**, чтобы на `/backoffice/operational-metrics` появилась ссылка «Открыть Grafana».

7. После работы выключить profile:

```bash
./vendor/bin/sail --profile observability down
```

---

#### Распределённая трассировка (OpenTelemetry + Jaeger)

**Зачем:** операционные **метрики** (Prometheus) показывают, как система в целом; **распределённая трассировка** — как прошла конкретная операция (HTTP → фоновое задание → исходящий буфер). Контекст — W3C `traceparent`; связь с журналом и записями аудита — по идентификатору трассировки. Падение Jaeger или доля выборки трасс **не** меняют финансовое состояние; метрики через OpenTelemetry **не** выгружаем.

- SDK через env `OTEL_*` (в Sail — `compose.yaml` на сервисе `laravel.test`; `OTEL_METRICS_EXPORTER=none`, метрики — Prometheus).
- Profile **`observability`** поднимает также **Jaeger**: UI `http://127.0.0.1:16686`, OTLP из приложения → `http://jaeger:4318`.
- Входящий заголовок **`traceparent`** (W3C); в ответах API — **`X-Trace-Id`**.
- Цепочка: HTTP → `ProcessTransactionJob` → outbox headers → `PublishOutboxMessageJob`.
- Имена сегментов: `SpanNames`; HTTP — шаблон маршрута (`api/v1/transactions/deposit`, …); этапы приёма операции — `ledgerpay.transaction.idempotency|persist|enqueue` (см. ADR-016 § «Семантика имён»).
- Подробнее: [ADR-016](./docs/architecture/adr-016-opentelemetry-tracing.md).

Тесты: `./vendor/bin/sail artisan test --filter=Tracing`

#### Транзакционный inbox (внешние события)

Идемпотентный приём webhook в PostgreSQL, асинхронная обработка в очереди `inbox`; постановка в Redis — планировщиком (`inbox:dispatch-pending`).

- Приём: `POST /api/v1/integrations/inbox/events` (Bearer `INBOX_DEMO_TOKEN`, не Sanctum).
- Уникальность: `(source, external_message_id)`; другое содержимое → HTTP 409.
- Демо-событие: `external.ping` → запись в `inbox_ping_receipts`.
- Готовность: проверка `inbox_backlog` (см. ADR-010).
- Метрики: `ledgerpay_inbox_*` (после `ledgerpay:metrics:refresh`).
- Backoffice: `/backoffice/inbox` (без тела сообщения в списке).
- Подробнее: [ADR-017](./docs/architecture/adr-017-inbox-pattern.md).

```bash
./vendor/bin/sail artisan test --filter=Inbox
```

---

## Нагрузочное тестирование и SQL-профилирование

Инструменты: Grafana k6, команды `performance:export-fixtures` и `performance:explain`.

- Сценарии: smoke, read API, приём deposit, конкуренция за один счёт (hot account).
- k6 в Docker: profile `performance` (`BASE_URL=http://laravel.test:80` внутри сети Sail).
- С хоста: `BASE_URL=http://localhost:8080`.

```bash
make perf-smoke
# В .env: PERFORMANCE_*=true, API_TOKEN="…" (admin), RATE=3, DURATION=30s, UUID счетов
make perf-read
make perf-money
make perf-hot
```

Токен, политики read (backoffice) и локальный `RATE`: [load-testing.md — быстрый старт](./docs/performance/load-testing.md#быстрый-старт-10-минут).

#### Локальный baseline (2026-11-27)

На Sail (`git_sha` `b6ed137`), `RATE=3`, `DURATION=30s`, Horizon включён. Пороги k6 — без ошибок; после money/hot — `reconciliation:run`: **7 совпало, 0 расхождений**. JSON-артефакты — локально в `load-tests/results/` (не в git).

| Сценарий | p95 HTTP |
|----------|----------|
| Read API (backoffice) | ~193 ms |
| Deposit (money) | ~274 ms |
| Hot account (один счёт) | ~416 ms |

Post-load: `performance:export-fixtures` (3 UUID в fixtures), `performance:explain` — Index Scan на `transactions-latest` (~2.7 ms execution).

Подробный отчёт: [docs/performance/reports/local-baseline-2026-11-27.md](./docs/performance/reports/local-baseline-2026-11-27.md).

SQL (только не-production, PERFORMANCE_TOOLING_ENABLED=true):
```bash
./vendor/bin/sail artisan performance:explain transactions-latest
```

Документация: [load-testing.md](./docs/performance/load-testing.md), [sql-explain.md](./docs/performance/sql-explain.md), [checklist.md](./docs/performance/checklist.md), [benchmark-template.md](./docs/performance/benchmark-template.md).
Не запускайте money movement против production-счетов.

---

## Возможные следующие шаги

Возможные направления развития проекта:

- **Scoped idempotency per customer** — отдельная область `Idempotency-Key` для каждого клиента.
- **Sanctum token abilities** — разграничение прав доступа для API-токенов.
- **Query/read services** — выписки и отчёты поверх проекций (базовые списки UI уже на read models, [ADR-014](./docs/architecture/adr-014-read-model-projections.md)).
- **Metrics** — сбор технических и бизнес-метрик системы.
- публичный маршрут показа — [сценарий для собеседования](./docs/interview/walkthrough.md).

---

## Ссылки на документы

| Документ | Ссылка |
| -------- | ------ |
| Индекс документации | [docs/index.md](./docs/index.md) |
| Журнал изменений | [CHANGELOG.md](./CHANGELOG.md) |
| Политика безопасности | [SECURITY.md](./SECURITY.md) |
| Сценарий для собеседования | [walkthrough.md](./docs/interview/walkthrough.md) |
| Чеклист релиза | [release-checklist.md](./docs/release/release-checklist.md) |
| Swagger UI | http://localhost/api/docs |
| OpenAPI | [ledgerpay.openapi.yaml](./docs/openapi/ledgerpay.openapi.yaml) |
| Swagger (как устроен) | [swagger.md](./docs/architecture/swagger.md) |
| ADR (оглавление) | [docs/architecture/README.md](./docs/architecture/README.md) |
| Контекстная диаграмма | [context.md](./docs/architecture/context.md) |
| Качество кода | [quality.md](./docs/quality.md) |
| EXPLAIN / планы запросов | [query-plan-inspector.md](./docs/database/query-plan-inspector.md) |
| Подробная архитектура | [README_ARCHITECTURE.md](./README_ARCHITECTURE.md) |
| Нагрузочное тестирование | [docs/performance/load-testing.md](./docs/performance/load-testing.md) |
| Ручной AI QA и AI-агенты | [docs/ai-qa.md](./docs/ai-qa.md) |

---

## Цель проекта

LedgerPay предназначен для демонстрации подходов к backend-разработке, в частности:

* проектирования REST API;
* организации бизнес-логики;
* транзакционной целостности;
* идемпотентности;
* конкурентного доступа к данным;
* асинхронной обработки;
* проектирования ledger и audit;
* автоматического тестирования;
* статического анализа;
* CI;
* документирования архитектурных решений.
