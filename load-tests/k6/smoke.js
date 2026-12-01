/**
 * @file Smoke-сценарий k6: проверка доступности API без авторизации.
 *
 * Запросы за итерацию: GET /api/v1/health/live, GET /api/v1/health/ready.
 * Профиль нагрузки: 1 VU, 30s, пауза 1s между итерациями.
 *
 * Переменные окружения:
 * - BASE_URL — lib/config.js (в Compose: http://laravel.test:80).
 *
 * Запуск: make perf-smoke
 *
 * @see ../../../docs/performance/load-testing.md
 */

import http from 'k6/http';
import {check, sleep} from 'k6';
import {API_URL} from './lib/config.js';

/** Пороги и параметры smoke (1 VU, 30s). */
export const options = {
    vus       : 1,
    duration  : '30s',
    thresholds: {
        http_req_failed  : ['rate<0.01'],
        checks           : ['rate>0.99'],
        http_req_duration: ['p(95)<500'],
    },
};

/** Одна итерация: liveness + readiness. */
export default function () {
    const live = http.get(`${API_URL}/health/live`, {
        tags: {name: 'GET /health/live'},
    });

    check(live, {'liveness HTTP 200': (r) => r.status === 200});

    const ready = http.get(`${API_URL}/health/ready`, {
        tags: {name: 'GET /health/ready'},
    });

    check(ready, {'readiness HTTP 200': (r) => r.status === 200});

    sleep(1);
}
