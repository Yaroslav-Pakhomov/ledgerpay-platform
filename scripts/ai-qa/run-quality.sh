#!/usr/bin/env bash
# Локальные проверки качества через Laravel Sail (без сбора diff).
# Создаёт: .ai-qa/reports/quality_*.log, LATEST_QUALITY, LATEST_QUALITY_STATUS.
# Перед первым запуском проверьте composer quality:ci и npm run build.
# Подробно: docs/ai-qa.md
#
# Использование: ./scripts/ai-qa/run-quality.sh
# Код выхода: ошибка quality:ci, иначе ошибка npm run build.

set -uo pipefail

# Намеренно без lib.sh: нет Git-режима и ограничителей области, только Sail-команды.
ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "Ошибка: запусти скрипт внутри Git-репозитория." >&2
  exit 1
}
cd "$ROOT" || exit 1

REPORT_DIR="$ROOT/.ai-qa/reports"
mkdir -p "$REPORT_DIR"

SAIL="$ROOT/vendor/bin/sail"
if [[ ! -x "$SAIL" ]]; then
  echo "Ошибка: не найден исполняемый $SAIL. Установи зависимости и проверь Laravel Sail." >&2
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
COMMIT="$(git rev-parse --short HEAD)"
LOG="$REPORT_DIR/quality_${STAMP}_${COMMIT}.log"

run_step() {
  local title="$1"
  shift
  echo
  echo "===== $title =====" | tee -a "$LOG"
  "$@" 2>&1 | tee -a "$LOG"
  # Код исходной команды после tee, не код tee.
  local status=${PIPESTATUS[0]}
  echo "Код завершения: $status" | tee -a "$LOG"
  return "$status"
}

echo "Запуск локальных проверок. Проверь заранее, что команды безопасны и используют тестовое окружение." | tee "$LOG"
echo "HEAD: $(git rev-parse HEAD)" | tee -a "$LOG"

quality_status=0
build_status=0

run_step "Composer quality:ci" "$SAIL" composer quality:ci || quality_status=$?
run_step "Frontend build" "$SAIL" npm run build || build_status=$?

# Указатели перезаписываются: агент читает LATEST_* , не ищет quality_*.log сам.
printf '%s\n' "$LOG" > "$REPORT_DIR/LATEST_QUALITY"
{
  echo "quality:ci=$quality_status"
  echo "npm build=$build_status"
  if ((quality_status != 0 || build_status != 0)); then
    echo "overall=FAIL"
  else
    echo "overall=PASS"
  fi
} > "$REPORT_DIR/LATEST_QUALITY_STATUS"

echo
echo "Лог: $LOG"
echo "Статус: $REPORT_DIR/LATEST_QUALITY_STATUS"

# Сначала код quality:ci; при успехе — код npm run build.
if ((quality_status != 0)); then
  exit "$quality_status"
fi
exit "$build_status"
