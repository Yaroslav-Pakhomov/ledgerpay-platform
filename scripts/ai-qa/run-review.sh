#!/usr/bin/env bash
# Сбор контекста для read-only review ИИ-ассистентом (diff + список файлов).
# Создаёт: review_*.md/diff/files, обновляет LATEST_SCOPE, LATEST_REVIEW, LATEST_REVIEW_DIFF.
# Подробно: docs/ai-qa.md
#
# Использование:
#   ./scripts/ai-qa/run-review.sh working [--feature NAME | --controller PATH | ...]
#   ./scripts/ai-qa/run-review.sh range <base> [--feature ...]
#   ./scripts/ai-qa/run-review.sh range-to <from> <to> [--feature ...]

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

ai_qa_parse_args "$@" || exit $?
ai_qa_validate_git_scope || exit 1
ai_qa_write_scope || exit 1

STAMP="$(date +%Y%m%d_%H%M%S)"
COMMIT="$(git rev-parse --short HEAD)"
REPORT="$AI_QA_REPORTS/review_${STAMP}_${COMMIT}.md"
DIFF="$AI_QA_REPORTS/review_${STAMP}_${COMMIT}.diff"
FILES_LIST="$AI_QA_REPORTS/review_${STAMP}_${COMMIT}.files"

# Именованные артефакты с меткой времени; LATEST_* — одна строка = путь к последнему прогону.
: > "$DIFF"
: > "$FILES_LIST"

# working: diff к HEAD + не игнорируемые untracked (без git add).
# range / range-to: только tracked-изменения между коммитами.

case "$AI_QA_GIT_MODE" in
  working)
    # Staged и unstaged относительно HEAD (не только индекс).
    git diff HEAD --binary > "$DIFF"
    git diff HEAD --name-only > "$FILES_LIST"
    # Добавляем не игнорируемые untracked-файлы. Файлы не индексируются.
    while IFS= read -r -d '' file; do
      printf '%s\n' "$file" >> "$FILES_LIST"
      {
        echo
        echo "===== UNTRACKED FILE: $file ====="
        # exit 1 при отличии от /dev/null — норма; иначе оборвётся цикл при set -e/pipefail.
        git diff --no-index --binary -- /dev/null "$file" || true
      } >> "$DIFF"
    done < <(git ls-files --others --exclude-standard -z)
    ;;
  range)
    git diff "$AI_QA_GIT_FROM" HEAD --binary > "$DIFF"
    git diff "$AI_QA_GIT_FROM" HEAD --name-only > "$FILES_LIST"
    ;;
  range-to)
    git diff "$AI_QA_GIT_FROM" "$AI_QA_GIT_TO" --binary > "$DIFF"
    git diff "$AI_QA_GIT_FROM" "$AI_QA_GIT_TO" --name-only > "$FILES_LIST"
    ;;
esac

{
  echo "# Контекст Code Review"
  echo
  echo "- Создано: $(date -Is)"
  echo "- HEAD: $(git rev-parse HEAD)"
  echo "- Git-режим: $AI_QA_GIT_MODE"
  echo "- Область: $AI_QA_SCOPE_TYPE"
  echo "- Значение: ${AI_QA_SCOPE_VALUE:-не задано}"
  echo "- Diff: $DIFF"
  echo "- Список файлов: $FILES_LIST"
  echo
  echo "## Список изменённых файлов"
  if [[ -s "$FILES_LIST" ]]; then
    cat "$FILES_LIST"
  else
    echo "Изменённые файлы не обнаружены."
  fi
  echo
  echo "## Следующие шаги"
  echo "Прочитай AGENTS.md, .agents/rules/, .ai-qa/agents/code-reviewer.md и .ai-qa/prompts/review.md."
  echo "Затем изучи diff, список файлов и необходимые связанные участки репозитория."
  echo "Работай read-only. Не исправляй код."
} > "$REPORT"

# Агент открывает путь из содержимого LATEST_REVIEW / LATEST_REVIEW_DIFF.
printf '%s\n' "$REPORT" > "$AI_QA_REPORTS/LATEST_REVIEW"
printf '%s\n' "$DIFF" > "$AI_QA_REPORTS/LATEST_REVIEW_DIFF"

echo "Контекст Code Review создан:"
echo "  $REPORT"
echo "  $DIFF"
echo "  $FILES_LIST"
echo "Указатель области: $AI_QA_REPORTS/LATEST_SCOPE"
