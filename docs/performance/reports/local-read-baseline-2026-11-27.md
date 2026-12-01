# Read API — local-read-baseline (2026-11-27)

Сводка серии: [local-baseline-2026-11-27.md](local-baseline-2026-11-27.md). Артефакт: `load-tests/results/local-read-baseline.json`.

## Данные от 27.11.2026

## Кратко

| Параметр | Значение |
|----------|----------|
| Сценарий / target | `local-read-baseline`, `http://laravel.test:80` |
| Нагрузка | 3 iter/s, 30s |
| `git_sha` | `b6ed137` |
| Итерации | **91** (~2.97/s) |
| HTTP-запросы | **273** (~8.9/s — по 3 запроса на итерацию) |
| Checks | **273/273** (rate 1) |
| `http_req_failed` | **0** |
| `business_errors` | **0** (порог `<0.02` — ок) |
| `dropped_iterations` | **0** |
| **p95 `http_req_duration{workload:read}`** | **~193 ms** (пороги `p95<500`, `p99<1500` — ок) |
| p95 общий `http_req_duration` | ~193 ms |
| p95 TTFB (`http_req_waiting`) | ~179 ms |
| p95 `iteration_duration` | ~603 ms (цикл из нескольких GET) |
| VUs | max 2 (для constant-arrival-rate это нормально) |

**Вывод:** backoffice права сработали; read-путь стабилен на слабой постоянной нагрузке, без 4xx/5xx и без срыва arrival rate.
