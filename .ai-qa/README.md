# Ручной AI QA для ledgerpay-platform

**Полное руководство:** [docs/ai-qa.md](../docs/ai-qa.md) (PhpStorm, Cursor, промпты, рабочий процесс).

## Назначение
Набор файлов для ручного запуска локальных проверок качества и последующего анализа изменений AI-агентами через AI Chat в PhpStorm или Cursor.

Система не запускает AI автоматически. Она не использует Git hooks и не требует Cursor CLI.

## Принцип работы
1. Разработчик запускает shell-скрипт в WSL2.
2. Скрипт собирает diff, список файлов и контекст области в `.ai-qa/reports/`.
3. При необходимости запускается локальная quality-команда.
4. Разработчик открывает AI Chat в PhpStorm и просит агента прочитать соответствующий prompt и файлы `LATEST_*`.
5. Агент анализирует репозиторий в режиме read-only.
6. Разработчик самостоятельно воспроизводит находки и принимает решение об исправлениях.

## Перед первым использованием
- Проверь, что `./vendor/bin/sail` существует и Sail-контейнеры запущены.
- Проверь реальные команды в `composer.json` и `package.json`.
- Проверь, что `quality:ci` не подключается к production-БД и не выполняет опасных операций.
- Убедись, что `.env` и секреты не попадают в отчёты.
- При добавлении областей в `.ai-qa/features.yml` сверяй пути с реальной структурой репозитория.
- Проверь скрипты: `bash -n scripts/ai-qa/*.sh`.
- Сделай скрипты исполняемыми: `chmod +x scripts/ai-qa/*.sh`.

## Области анализа
Скрипты поддерживают один функциональный ограничитель за запуск:
- `--all` — вся область изменений;
- `--feature <name>` — область из `features.yml`;
- `--controller <path>` — контроллер и связанный контекст;
- `--endpoint "<METHOD /path>"` — endpoint;
- `--request-file <path>` — файл требований.

Git-область:
- `working` — текущие staged/unstaged изменения и неигнорируемые untracked-файлы;
- `range <base>` — изменения от базового коммита до текущего `HEAD`;
- `range-to <from> <to>` — изменения между двумя коммитами.

Можно совместить один Git-режим и один функциональный ограничитель, например:
`./scripts/ai-qa/run-review.sh working --feature transactions`

Ограничитель описывает фокус анализа, а не гарантированную границу всех зависимостей. Агент должен изучить необходимые связанные файлы.

## Команды

### Только локальные проверки качества
`./scripts/ai-qa/run-quality.sh`

Запускает:
- `./vendor/bin/sail composer quality:ci`
- `./vendor/bin/sail npm run build`

Перед запуском проверь содержимое `quality:ci`: даже CI-ориентированная команда может очищать кэш, обращаться к БД или создавать build-артефакты. Скрипт записывает логи в `.ai-qa/reports/`.

### Только сбор контекста для Code Review
- `./scripts/ai-qa/run-review.sh working`
- `./scripts/ai-qa/run-review.sh working --feature transactions`
- `./scripts/ai-qa/run-review.sh range abc1234 --feature ledger`
- `./scripts/ai-qa/run-review.sh range abc1234 --feature inbox`
- `./scripts/ai-qa/run-review.sh range abc1234 --feature outbox`
- `./scripts/ai-qa/run-review.sh range-to abc1234 def5678 --all`

### Полный локальный QA-проход
- `./scripts/ai-qa/run-qa.sh working`
- `./scripts/ai-qa/run-qa.sh working --feature transactions`
- `./scripts/ai-qa/run-qa.sh working --request-file .ai-qa/requests/refund.md`

`run-qa.sh` собирает review-контекст, затем запускает quality-команды. Важно: при `range`/`range-to` diff относится к указанным коммитам, но quality-команды всё равно запускаются на текущем рабочем дереве.

## Файлы-указатели
- `LATEST_SCOPE` — выбранная область и инструкции;
- `LATEST_REVIEW` — путь к контексту review;
- `LATEST_REVIEW_DIFF` — путь к diff;
- `LATEST_QUALITY` — путь к логу quality;
- `LATEST_QUALITY_STATUS` — код завершения quality;
- `LATEST_QA` — сводный QA-контекст.

Открывай содержимое этих файлов: в них записаны пути к актуальным артефактам. Не предполагай, что AI Chat автоматически видит stdout терминала.

## Работа через AI Chat в PhpStorm

### Code Review
Попроси AI Chat:
«Прочитай `AGENTS.md`, `.agents/rules/`, `.ai-qa/agents/code-reviewer.md`, `.ai-qa/prompts/review.md`, затем открой `.ai-qa/reports/LATEST_SCOPE`, `LATEST_REVIEW`, `LATEST_REVIEW_DIFF` и проведи анализ строго по инструкциям. Ничего не изменяй».

### QA
«Прочитай `AGENTS.md`, `.agents/rules/`, `.ai-qa/agents/qa-engineer.md`, `.ai-qa/prompts/qa.md`, затем открой `LATEST_SCOPE`, `LATEST_QA`, `LATEST_REVIEW`, `LATEST_QUALITY` и связанный контекст. Проведи функциональный анализ read-only».

### Security Review
«Прочитай базовые правила, `.agents/rules/security.md`, `.ai-qa/agents/security-reviewer.md`, `.ai-qa/prompts/security.md` и текущие файлы контекста. Проведи read-only security review».

### Architecture Review
«Прочитай базовые правила, применимые правила, `.ai-qa/agents/architecture-reviewer.md`, `.ai-qa/prompts/architecture.md` и текущие файлы контекста. Проведи read-only architecture review».

Если агент не может открыть файл по указателю, вставь его содержимое или открой файл вручную. Не проси агента выполнять исправления в рамках QA.

## Важные ограничения
- Скрипты создают отчёты и логи в `.ai-qa/reports/`; это ожидаемая запись файлов скриптом, а не агентом.
- `run-quality.sh` может создавать обычные кэш- и build-артефакты командами проекта.
- Не запускай проверки против production-БД.
- `working` включает изменения tracked-файлов и неигнорируемые untracked-файлы, но не включает ignored-файлы.
- `git diff` не включает содержимое неотслеживаемых ignored-файлов.
- Не запускай `quality:ci`, пока не проверил реальные команды Composer.
- Скрипты не гарантируют полную эквивалентность GitHub Actions/CI: CI может поднимать отдельные сервисы и задавать переменные окружения.
