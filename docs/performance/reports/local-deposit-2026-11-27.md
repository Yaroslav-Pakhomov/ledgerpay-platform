# Deposit — local-deposit (2026-11-27)

Сводка серии: [local-baseline-2026-11-27.md](local-baseline-2026-11-27.md). Артефакт: `load-tests/results/local-deposit.json`.

## Данные от 27.11.2026

## Кратко

| Параметр| Значение|
|---|---|
| Сценарий | `local-deposit`, 3 iter/s, 30s |
| `git_sha` | `b6ed137` |
| Итерации / HTTP | **91** (~3.01/s), 1 POST на итерацию |
| Checks | **91/91** |
| `http_req_failed` | **0** |
| `acceptance_errors` | **0** (порог `<0.01` ✓) |
| `dropped_iterations` | **0** |
| **p95 `http_req_duration{workload:money}`** | **~274 ms** (пороги p95&lt;1000, p99&lt;2000 ✓) |
| p95 TTFB (`http_req_waiting`) | ~254 ms |

Смысл сценария здесь — **HTTP-приём** deposit (201 + `data.uuid`), не полная латентность ledger/очереди; при ~200 ms на POST для 3 rps это хороший локальный sanity.

