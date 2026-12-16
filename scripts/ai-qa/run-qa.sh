#!/usr/bin/env bash
# Полный ручной проход: review-контекст, затем run-quality.sh, сводка qa_*.md и LATEST_QA.
# Подробно: docs/ai-qa.md
#
# Важно: для range/range-to diff строится по указанным коммитам,
#        а quality:ci и npm run build — на текущем рабочем дереве.
#
# Использование: те же аргументы, что у run-review.sh

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib.sh"

ai_qa_parse_args "$@" || exit $?
ai_qa_validate_git_scope || exit 1

# LATEST_SCOPE создаёт run-review.sh (внутри — ai_qa_write_scope).
# run-review повторно разберёт аргументы и соберёт diff-контекст.
"$SCRIPT_DIR/run-review.sh" "$@"
review_status=$?
if ((review_status != 0)); then
  echo "Ошибка при подготовке review-контекста." >&2
  exit "$review_status"
fi

# quality выполняем после успешного review; код выхода run-qa = код quality (см. конец).
quality_status=0
"$SCRIPT_DIR/run-quality.sh" || quality_status=$?

STAMP="$(date +%Y%m%d_%H%M%S)"
COMMIT="$(git rev-parse --short HEAD)"
QA_REPORT="$AI_QA_REPORTS/qa_${STAMP}_${COMMIT}.md"

{
  echo "# Сводный контекст AI QA"
  echo
  echo "- Создано: $(date -Is)"
  echo "- HEAD: $(git rev-parse HEAD)"
  echo "- Git-режим: $AI_QA_GIT_MODE"
  echo "- Область: $AI_QA_SCOPE_TYPE"
  echo "- Значение: ${AI_QA_SCOPE_VALUE:-не задано}"
  echo "- Review context: $(cat "$AI_QA_REPORTS/LATEST_REVIEW")"
  echo "- Diff: $(cat "$AI_QA_REPORTS/LATEST_REVIEW_DIFF")"
  echo
  if [[ -f "$AI_QA_REPORTS/LATEST_QUALITY" ]]; then
    echo "- Quality log: $(cat "$AI_QA_REPORTS/LATEST_QUALITY")"
  else
    echo "- Quality log: отсутствует"
  fi
  echo "- Quality exit code: $quality_status"
  echo
  echo "## Инструкции"
  echo "Прочитай AGENTS.md, применимые .agents/rules/, .ai-qa/agents/qa-engineer.md и .ai-qa/prompts/qa.md."
  echo "Открой LATEST_SCOPE, LATEST_REVIEW, LATEST_REVIEW_DIFF, LATEST_QUALITY и LATEST_QUALITY_STATUS, если они существуют."
  echo "Проведи функциональный анализ в режиме read-only. Не создавай тесты и не исправляй код."
  echo
  echo "Важно: если Git-режим range или range-to, diff относится к указанному диапазону коммитов, но quality-команды запускались на текущем рабочем дереве."
} > "$QA_REPORT"

printf '%s\n' "$QA_REPORT" > "$AI_QA_REPORTS/LATEST_QA"

echo
echo "Сводный QA-контекст: $QA_REPORT"
echo "Quality exit code: $quality_status"

# Ненулевой quality не удаляет уже записанные review-артефакты и LATEST_QA.
exit "$quality_status"
