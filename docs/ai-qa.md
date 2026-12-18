# Ручной AI QA и работа с AI-агентами

Руководство по использованию `AGENTS.md`, `.agents/`, `.ai-qa/` и `scripts/ai-qa/` в проекте **ledgerpay-platform**.

Система рассчитана на **ручной** запуск из терминала WSL2 и последующий анализ через **AI Chat в PhpStorm** или **Cursor Agent**. Нет Git hooks, автозапуска на коммит и обязательного Cursor CLI.

AI-агенты в сценариях QA работают в режиме **read-only**: анализируют и формируют находки, **не исправляют** код, тесты и конфигурацию и **не меняют** Git-состояние.

## Язык инструкций

Все правила, роли, промпты и README — **на русском**. Это не мешает анализу PHP, Laravel, SQL и англоязычных имён в коде.

На **английском** оставляют только идентификаторы, которые должны совпадать с проектом: пути файлов, классы, методы, CLI (`quality:ci`, `partitions:*`), HTTP-методы, ключи в `features.yml`, имена веток.

## Структура комплекта

| Файл или каталог | Назначение |
|------------------|------------|
| `AGENTS.md` | Главные правила для всех AI-агентов |
| `.agents/README.md` | Как сочетать базовые и тематические правила |
| `.agents/rules/*.md` | security, financial-domain, laravel, testing |
| `.cursor/rules/ai-qa.mdc` | Правило Cursor для задач AI QA (подключать вручную) |
| `.ai-qa/agents/` | Роли: code-reviewer, qa-engineer, security-reviewer, architecture-reviewer |
| `.ai-qa/prompts/` | Сценарии запуска каждой роли |
| `.ai-qa/features.yml` | Карта функциональных областей (`--feature`) |
| `.ai-qa/requests/` | Требования и критерии приёмки |
| `.ai-qa/reports/` | Локальные отчёты и указатели `LATEST_*` |
| `scripts/ai-qa/` | `run-quality.sh`, `run-review.sh`, `run-qa.sh`, `lib.sh` |

Краткая справка по командам: [`.ai-qa/README.md`](../.ai-qa/README.md).

## Первоначальная настройка

Из корня репозитория в WSL2:

```bash
chmod +x scripts/ai-qa/*.sh
bash -n scripts/ai-qa/lib.sh scripts/ai-qa/run-quality.sh scripts/ai-qa/run-review.sh scripts/ai-qa/run-qa.sh
```

1. **Sail** — `./vendor/bin/sail` доступен, контейнеры запущены (для `run-quality` / `run-qa`).
2. **`features.yml`** — карта областей (`transactions`, `accounts`, `ledger`, `outbox`, `inbox`). При расширении сверяйте пути с `README_ARCHITECTURE.md` и фактическим деревом `app/`.
3. **`composer quality:ci`** и **`npm run build`** — проверьте в `composer.json` / `package.json`, что команды не подключаются к production-БД и не выполняют нежелательных операций.
4. **`.gitignore`** — отчёты в `.ai-qa/reports/` не обязаны коммититься (в проекте уже настроено):

```gitignore
# AI QA generated reports
.ai-qa/reports/*
!.ai-qa/reports/.gitkeep

# Local AI QA configuration
.ai-qa/config.env
```

Если переносите комплект из архива в существующий репозиторий, **не заменяйте** `.gitignore` целиком — добавьте только эти строки, если их ещё нет.

## Иерархия инструкций для агента

1. `AGENTS.md` — всегда.
2. Подходящие файлы из `.agents/rules/` (например `security.md` для security review).
3. Роль из `.ai-qa/agents/<role>.md`.
4. Сценарий из `.ai-qa/prompts/<scenario>.md`.
5. Артефакты последнего запуска: `.ai-qa/reports/LATEST_*` и файлы, на которые они указывают.

Тематические правила **не отменяют** read-only из `AGENTS.md`.

## Запуск скриптов

Все команды — из корня репозитория в WSL2.

### Git-область (один режим на запуск)

| Режим | Смысл |
|-------|--------|
| `working` | Изменения относительно `HEAD` + неигнорируемые untracked |
| `range <base>` | От `<base>` до текущего `HEAD` |
| `range-to <from> <to>` | Между двумя коммитами |

### Функциональный ограничитель (не больше одного за запуск)

- `--all` — вся область изменений;
- `--feature <name>` — область из `features.yml`;
- `--controller <path>` — контроллер и связанный контекст;
- `--endpoint "METHOD /path"` — endpoint;
- `--request-file <path>` — файл требований.

Пример: `./scripts/ai-qa/run-review.sh working --feature transactions` (при необходимости уточните области в `features.yml`).

Ограничитель задаёт **фокус** анализа, а не жёсткую границу всех зависимостей. Агент должен при необходимости изучить связанные файлы.

### Варианты запуска

**Только проверки качества**

```bash
./scripts/ai-qa/run-quality.sh
```

Запускает `./vendor/bin/sail composer quality:ci` и `./vendor/bin/sail npm run build`. Логи — в `.ai-qa/reports/`.

**Только контекст Code Review**

```bash
./scripts/ai-qa/run-review.sh working
./scripts/ai-qa/run-review.sh working --feature transactions
./scripts/ai-qa/run-review.sh working --controller app/Http/Controllers/Api/TransactionController.php
./scripts/ai-qa/run-review.sh working --endpoint "POST /api/v1/transactions"
./scripts/ai-qa/run-review.sh working --request-file .ai-qa/requests/refund.md
./scripts/ai-qa/run-review.sh range abc1234 --feature ledger
./scripts/ai-qa/run-review.sh range abc1234 --feature inbox
./scripts/ai-qa/run-review.sh range-to abc1234 def5678 --all
```

**Полный локальный AI QA**

```bash
./scripts/ai-qa/run-qa.sh working
./scripts/ai-qa/run-qa.sh working --feature transactions
./scripts/ai-qa/run-qa.sh working --request-file .ai-qa/requests/refund.md
./scripts/ai-qa/run-qa.sh range abc1234
./scripts/ai-qa/run-qa.sh range-to abc1234 def5678 --feature transactions
```

`run-qa.sh` собирает review-контекст, затем запускает quality-команды.

При `range` / `range-to` **diff** строится по указанным коммитам, но **quality** выполняется на **текущем** рабочем дереве.

### Указатели после запуска

Откройте содержимое (там пути к артефактам):

- `LATEST_SCOPE` — выбранная область и инструкции;
- `LATEST_REVIEW`, `LATEST_REVIEW_DIFF` — контекст и diff для review;
- `LATEST_QA` — сводный QA-контекст;
- `LATEST_QUALITY`, `LATEST_QUALITY_STATUS` — лог и код завершения quality.

Агент **не видит** stdout терминала автоматически.

## PhpStorm AI Chat

Отдельный плагин или пункт меню для этого комплекта **не требуется**. Workflow:

1. Запустить скрипт в WSL.
2. Открыть AI Chat.
3. Вставить промпт ниже.
4. При необходимости открыть файлы `LATEST_*` вручную или вставить их содержимое.

Опционально: в настройках project AI instructions можно указать `AGENTS.md`, чтобы базовые ограничения подхватывались чаще. Явный промпт со списком файлов всё равно надёжнее.

### Code Review

```
Прочитай AGENTS.md, .agents/rules/,
.ai-qa/agents/code-reviewer.md и .ai-qa/prompts/review.md.

Затем открой файлы:
.ai-qa/reports/LATEST_SCOPE
.ai-qa/reports/LATEST_REVIEW
.ai-qa/reports/LATEST_REVIEW_DIFF

Изучи указанные контексты и проведи полноценный Code Review.

Проверь бизнес-логику, безопасность, финансовые операции,
транзакции, конкурентность, обработку ошибок и тесты.

Работай строго в режиме read-only.
Не изменяй код, тесты и конфигурацию.
Не исправляй найденные проблемы.
```

### QA Engineer

```
Прочитай AGENTS.md, .agents/rules/,
.ai-qa/agents/qa-engineer.md и .ai-qa/prompts/qa.md.

Открой файлы LATEST_SCOPE, LATEST_QA,
LATEST_REVIEW, LATEST_QUALITY и связанные с ними отчёты
(пути — в .ai-qa/reports/).

Проведи функциональный QA-анализ выбранной области.

Проверь позитивные, негативные, граничные сценарии,
переходы состояний, авторизацию, повторные запросы,
финансовые ограничения и существующее тестовое покрытие.

Составь матрицу сценариев и список ручных проверок.

Работай строго в режиме read-only.
Не создавай и не изменяй тесты.
Не исправляй код.
```

### Security Reviewer

```
Прочитай AGENTS.md, .agents/rules/security.md,
.ai-qa/agents/security-reviewer.md
и .ai-qa/prompts/security.md.

Изучи текущую область анализа и связанные файлы
(в т.ч. LATEST_SCOPE и артефакты из .ai-qa/reports/).

Проведи Security Review:
проверь авторизацию, IDOR, валидацию,
mass assignment, SQL injection, XSS, SSRF,
webhook, утечки данных и race conditions.

Для каждой находки укажи доказательства,
предусловия и возможный сценарий эксплуатации.

Не эксплуатируй уязвимости.
Не изменяй код.
Работай строго в режиме read-only.
```

### Architecture Reviewer

```
Прочитай AGENTS.md, применимые правила из .agents/rules/,
.ai-qa/agents/architecture-reviewer.md
и .ai-qa/prompts/architecture.md.

Изучи выбранную функциональную область и связанные компоненты
(в т.ч. LATEST_SCOPE и артефакты из .ai-qa/reports/).

Проведи Architecture Review:
проверь границы модулей, зависимости,
распределение бизнес-логики, транзакционные границы,
связность, дублирование и тестируемость.

При необходимости сверяй решения с ADR в docs/architecture/ (read-only).

Укажи конкретные архитектурные риски
и обоснуй каждую рекомендацию.

Не проводи рефакторинг.
Не изменяй файлы.
Работай строго в режиме read-only.
```

## Cursor

- **`AGENTS.md`** — подхватывается как правила workspace для агента в этом проекте.
- **AI QA** — в чате укажите правило **`ai-qa`** (@ Rules) или явно перечислите те же файлы, что для PhpStorm.
- **Ask mode** — только ответы и анализ без правок; для исправления кода — Agent mode (это уже **не** сценарий QA read-only, если не оговорено отдельно).
- Скрипты запускайте в WSL в корне проекта; затем дайте агенту `LATEST_*`.

## Скрипт, diff и проверка «текущего состояния»

Скрипты **не запускают** ИИ и **не выбирают** роль. Они собирают артефакты в `.ai-qa/reports/` и обновляют `LATEST_*`. Каждый новый запуск **перезаписывает** указатели последнего прогона.

### Что попадает в diff

| Git-режим | Содержимое diff |
|-----------|-----------------|
| `working` | Отличия **рабочей копии от `HEAD`** (staged и unstaged) + неигнорируемые untracked-файлы |
| `range <base>` | Изменения **между коммитом `<base>` и `HEAD`** (только закоммиченное) |
| `range-to <from> <to>` | Изменения **между двумя коммитами** |

В diff **не** попадает весь репозиторий «как на диске», если нет отличий от выбранных коммитов или `HEAD`. Если `<base>` совпадает с `HEAD`, diff будет **пустым**.

`--all`, `--feature`, `--controller`, `--endpoint`, `--request-file` задают **фокус** в `LATEST_SCOPE` и для ассистента (см. `.ai-qa/features.yml`). Пути из YAML в diff **автоматически не подставляются** — агент читает карту областей и код по промпту.

### Роли и несколько запусков скрипта

| Задача | Как |
|--------|-----|
| Одна область, **несколько ролей** (ревью, QA, безопасность, архитектура) | **Один** `run-review.sh` или `run-qa.sh`, затем отдельные чаты с разными `agents/*.md` и `prompts/*.md` на **одних** `LATEST_*` |
| Несколько **разных фокусов** (разные `--feature` и т.д.) | **Отдельный** запуск скрипта на каждый фокус; после каждого — свой анализ |

### Проверка кода без незакоммиченных правок

При чистом `git status` diff для `working` обычно **пустой** — это нормально.

1. **Скрипт + чат:** `./scripts/ai-qa/run-review.sh working --feature <имя>` — фокус в `LATEST_SCOPE`; в промпте попросите изучить `paths` и `related` из `features.yml` (diff может быть пустым).
2. **Только чат:** `AGENTS.md`, `.agents/rules/`, роль, `prompts/review.md`, **явная область** из `features.yml`, формат находок по `code-reviewer.md`; `LATEST_*` не обязательны.

Весь репозиторий одним запросом не рекомендуется — по очереди области из `features.yml` (`transactions`, `accounts`, `ledger`, `outbox`, `inbox`).

Для локальных проверок без привязки к diff: `./scripts/ai-qa/run-quality.sh` или `run-qa.sh` (логи в `LATEST_QUALITY`).

### Пример промпта (аудит области без diff)

```
Прочитай AGENTS.md, применимые .agents/rules/, .ai-qa/agents/code-reviewer.md
и .ai-qa/prompts/review.md, .ai-qa/features.yml.

Область: <имя> — paths и related. Diff не используй (или открой LATEST_SCOPE после run-review.sh).

Оцени текущее состояние кода read-only. Находки — по code-reviewer.md. Не изменяй файлы.
```

## Рекомендуемый рабочий процесс

1. Разработка — код и тесты пишете вы.
2. Ручной запуск, например `./scripts/ai-qa/run-qa.sh working --feature transactions`.
3. Code Review — чат с ролью code-reviewer, read-only (тот же контекст `LATEST_*`).
4. QA-анализ — при необходимости **новый чат** с qa-engineer (скрипт не обязательно повторять).
5. Security Review и Architecture Review — по необходимости, отдельные роли на том же контексте.
6. Вы воспроизводите находки.
7. Вы исправляете код вне режима QA-агента.
8. Повторный прогон скриптов и review.

**С чего начать (есть незакоммиченные правки):** `./scripts/ai-qa/run-review.sh working --feature transactions`, при необходимости `./scripts/ai-qa/run-qa.sh`; затем роли ассистента **по очереди** на одних `LATEST_*` (см. [Скрипт, diff и проверка «текущего состояния»](#скрипт-diff-и-проверка-текущего-состояния)).

**С чего начать (чистое дерево, обзор кода):** `run-review.sh working --feature …` для фокуса в `LATEST_SCOPE` или промпт без скрипта с областью из `features.yml` (diff может быть пустым).

## Ограничения и ожидания

- Read-only — **поведенческое** правило агента, не sandbox ОС. В Agent mode не просите «починить» в том же чате, где шёл QA.
- Скрипты **пишут** в `.ai-qa/reports/` — это ожидаемо (делает bash, не агент).
- Quality может создавать cache- и build-артефакты проекта.
- Локальные скрипты **не гарантируют** полную идентичность GitHub Actions (сервисы, переменные окружения).
- `working` включает tracked-изменения и неигнорируемые untracked; ignored-файлы в diff не попадают.
- Скрипт **не снимает слепок всего репозитория**: без diff ассистент опирается на `features.yml`, промпт и просмотр файлов в репозитории.
- Не открывайте `.env` и секреты в отчёты; агент не должен выводить их содержимое (`AGENTS.md` §3).
- Формат находок — по `AGENTS.md` §7 (идентификатор, severity, статус, путь, доказательства, сценарий проверки).

## Связанная документация

- [Индекс документации](index.md)
- [Quality gates](quality.md)
- [Архитектура продукта](../README_ARCHITECTURE.md)
- [ADR и архитектурный контекст](architecture/README.md)
