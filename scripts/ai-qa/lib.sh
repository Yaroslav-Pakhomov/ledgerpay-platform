#!/usr/bin/env bash

# Общая библиотека для ручных AI QA-скриптов.
# Скрипты предназначены для запуска из WSL2.

# Переменные AI_QA_* и разбор аргументов для run-review.sh / run-qa.sh.
# --feature: ключ должен быть в .ai-qa/features.yml; paths/routes в отчёт
#            автоматически не попадают — агент читает features.yml по промпту.

set -uo pipefail

# При source из run-review/run-qa — ошибка через return; при прямом запуске — exit.
AI_QA_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Ошибка: команда должна запускаться внутри Git-репозитория." >&2
  return 1 2>/dev/null || exit 1
}
cd "$AI_QA_ROOT" || exit 1

AI_QA_DIR="$AI_QA_ROOT/.ai-qa"
AI_QA_REPORTS="$AI_QA_DIR/reports"
AI_QA_FEATURES="$AI_QA_DIR/features.yml"

AI_QA_GIT_MODE=""
AI_QA_GIT_FROM=""
AI_QA_GIT_TO=""
AI_QA_SCOPE_TYPE="all"
AI_QA_SCOPE_VALUE=""
AI_QA_REQUEST_FILE=""

ai_qa_usage() {
  cat <<'EOF'
Использование:
  run-review.sh <working|range BASE|range-to FROM TO> [ограничитель]
  run-qa.sh     <working|range BASE|range-to FROM TO> [ограничитель]

Ограничитель (только один):
  --all
  --feature NAME
  --controller PATH
  --endpoint "METHOD /path"
  --request-file PATH
EOF
}

ai_qa_error() {
  echo "Ошибка: $*" >&2
  ai_qa_usage >&2
  return 2
}

# Первый аргумент — Git-режим; далее не более одного ограничителя области.
ai_qa_parse_args() {
  if (($# < 1)); then
    ai_qa_error "не указан Git-режим"
    return $?
  fi

  AI_QA_GIT_MODE="$1"
  shift

  case "$AI_QA_GIT_MODE" in
    working)
      ;;
    range)
      (($# >= 1)) || { ai_qa_error "для range нужен базовый коммит"; return $?; }
      AI_QA_GIT_FROM="$1"
      shift
      ;;
    range-to)
      (($# >= 2)) || { ai_qa_error "для range-to нужны два коммита"; return $?; }
      AI_QA_GIT_FROM="$1"
      AI_QA_GIT_TO="$2"
      shift 2
      ;;
    *)
      ai_qa_error "неизвестный Git-режим: $AI_QA_GIT_MODE"
      return $?
      ;;
  esac

  # Второй --feature / --controller и т.д. — ошибка (scope_seen).
  local scope_seen=0
  while (($#)); do
    case "$1" in
      --all)
        ((scope_seen == 0)) || { ai_qa_error "можно указать только один ограничитель"; return $?; }
        scope_seen=1
        AI_QA_SCOPE_TYPE="all"
        shift
        ;;
      --feature|--controller|--endpoint|--request-file)
        (($# >= 2)) || { ai_qa_error "после $1 требуется значение"; return $?; }
        ((scope_seen == 0)) || { ai_qa_error "можно указать только один ограничитель"; return $?; }
        scope_seen=1
        case "$1" in
          --feature) AI_QA_SCOPE_TYPE="feature" ;;
          --controller) AI_QA_SCOPE_TYPE="controller" ;;
          --endpoint) AI_QA_SCOPE_TYPE="endpoint" ;;
          --request-file) AI_QA_SCOPE_TYPE="request-file" ;;
        esac
        AI_QA_SCOPE_VALUE="$2"
        if [[ "$1" == "--request-file" ]]; then
          AI_QA_REQUEST_FILE="$2"
        fi
        shift 2
        ;;
      *)
        ai_qa_error "неизвестный аргумент: $1"
        return $?
        ;;
    esac
  done

  if [[ "$AI_QA_SCOPE_TYPE" == "request-file" && ! -f "$AI_QA_REQUEST_FILE" ]]; then
    ai_qa_error "файл требований не найден: $AI_QA_REQUEST_FILE"
    return $?
  fi

  # Имя области в YAML; paths/routes агент читает из features.yml сам (см. промпты .ai-qa/).
  if [[ "$AI_QA_SCOPE_TYPE" == "feature" ]]; then
    [[ -f "$AI_QA_FEATURES" ]] || { ai_qa_error "не найден $AI_QA_FEATURES"; return $?; }
    # Ключ на верхнем уровне под features: ровно два пробела перед именем.
    if ! grep -Eq "^[[:space:]]{2}${AI_QA_SCOPE_VALUE}:" "$AI_QA_FEATURES"; then
      ai_qa_error "область '$AI_QA_SCOPE_VALUE' не найдена в features.yml"
      return $?
    fi
  fi

  # Только предупреждение: review можно запустить до создания файла.
  if [[ "$AI_QA_SCOPE_TYPE" == "controller" && ! -e "$AI_QA_SCOPE_VALUE" ]]; then
    echo "Предупреждение: путь контроллера пока не найден: $AI_QA_SCOPE_VALUE" >&2
  fi
}

ai_qa_validate_git_scope() {
  case "$AI_QA_GIT_MODE" in
    working) ;;
    range)
      git rev-parse --verify "${AI_QA_GIT_FROM}^{commit}" >/dev/null 2>&1 || {
        echo "Ошибка: базовый коммит не найден: $AI_QA_GIT_FROM" >&2
        return 1
      }
      # BASE должен быть предком HEAD, иначе диапазон до текущей ветки неоднозначен.
      git merge-base --is-ancestor "$AI_QA_GIT_FROM" HEAD || {
        echo "Ошибка: базовый коммит не является предком текущего HEAD." >&2
        return 1
      }
      ;;
    range-to)
      git rev-parse --verify "${AI_QA_GIT_FROM}^{commit}" >/dev/null 2>&1 || {
        echo "Ошибка: коммит не найден: $AI_QA_GIT_FROM" >&2
        return 1
      }
      git rev-parse --verify "${AI_QA_GIT_TO}^{commit}" >/dev/null 2>&1 || {
        echo "Ошибка: коммит не найден: $AI_QA_GIT_TO" >&2
        return 1
      }
      ;;
  esac
}

ai_qa_write_scope() {
  # LATEST_SCOPE перезаписывается при каждом run-review/run-qa (указатель на последний прогон).
  mkdir -p "$AI_QA_REPORTS"
  {
    echo "# Контекст области AI QA"
    echo
    echo "- Репозиторий: $AI_QA_ROOT"
    echo "- Git-режим: $AI_QA_GIT_MODE"
    echo "- Текущий HEAD: $(git rev-parse HEAD)"
    echo "- Тип области: $AI_QA_SCOPE_TYPE"
    echo "- Значение области: ${AI_QA_SCOPE_VALUE:-не задано}"
    echo
    case "$AI_QA_GIT_MODE" in
      range) echo "- Базовый коммит: $AI_QA_GIT_FROM" ;;
      range-to)
        echo "- Начальный коммит: $AI_QA_GIT_FROM"
        echo "- Конечный коммит: $AI_QA_GIT_TO"
        ;;
    esac
    if [[ -n "$AI_QA_REQUEST_FILE" ]]; then
      echo "- Файл требований: $AI_QA_REQUEST_FILE"
    fi
    echo
    echo "## Инструкции агенту"
    echo "- Прочитай AGENTS.md и относящиеся правила .agents/rules/."
    echo "- Используй выбранную роль и соответствующий prompt из .ai-qa/."
    echo "- Ограничитель — фокус анализа, а не запрет изучать необходимые зависимости."
    echo "- Работай read-only: не меняй код, тесты, конфигурацию и Git-состояние."
    echo "- Не исправляй найденные проблемы и не используй production-данные."
  } > "$AI_QA_REPORTS/LATEST_SCOPE"
}
