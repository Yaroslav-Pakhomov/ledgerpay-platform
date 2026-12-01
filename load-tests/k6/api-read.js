/**
 * @file Read-нагрузка: авторизованные GET (me, transactions, accounts).
 *
 * Исполнитель: constant-arrival-rate (RATE итераций/с; в итерации 3 HTTP-запроса).
 * Авторизация: {@link accessToken} — предпочтительно API_TOKEN (иначе login, лимит throttle:auth).
 *
 * Переменные окружения:
 * - BASE_URL — lib/config.js (Compose: http://laravel.test:80)
 * - API_TOKEN — Bearer (рекомендуется)
 * - EMAIL, PASSWORD — fallback login
 * - RATE, DURATION, PRE_ALLOCATED_VUS, MAX_VUS, READ_P95_MS
 * - SCENARIO, RESULT_FILE, GIT_SHA — отчёт (lib/report.js)
 *
 * Laravel: PERFORMANCE_TOOLING_ENABLED + PERFORMANCE_RELAXED_RATE_LIMITS (иначе 429 на read).
 *
 * @see ../../../docs/performance/load-testing.md
 */

import http from 'k6/http';
import {check} from 'k6';
import {Rate} from 'k6/metrics';
import {
    API_URL,
    DURATION,
    jsonOrNull,
    MAX_VUS,
    PRE_ALLOCATED_VUS,
    RATE,
    READ_P95_MS,
    requestHeaders,
} from './lib/config.js';
import {accessToken} from './lib/auth.js';
import {handleSummary} from './lib/report.js';

export {handleSummary};

/** Кастомная метрика: доля бизнес-ошибок (не 200 / невалидное тело). */
const businessErrors = new Rate('business_errors');

/** Сценарий api_read и пороги latency/failed/business_errors. */
export const options = {
    scenarios : {
        api_read: {
            executor: 'constant-arrival-rate',
            rate: RATE,
            timeUnit: '1s',
            duration: DURATION,
            preAllocatedVUs: PRE_ALLOCATED_VUS,
            maxVUs: MAX_VUS,
            exec: 'readScenario',
        },
    },
    thresholds: {
        'http_req_duration{workload:read}': [`p(95)<${READ_P95_MS}`, 'p(99)<1500'],
        'http_req_failed{workload:read}'  : ['rate<0.02'],
        business_errors                   : ['rate<0.02'],
        dropped_iterations                : ['count<1'],
    },
};

/**
 * Итерация read-сценария (вызывается сценарием api_read).
 *
 * @returns {void}
 */
export function readScenario() {
    const token = accessToken();
    const headers = requestHeaders(token);

    const me = http.get(`${API_URL}/auth/me`, {headers, tags: {name: 'GET /auth/me', workload: 'read'},});

    check(me, {'me HTTP 200': (r) => r.status === 200});
    businessErrors.add(me.status !== 200);

    const transactions = http.get(`${API_URL}/transactions?limit=50`, {
        headers,
        tags: {name: 'GET /transactions', workload: 'read'},
    });

    const txBody = jsonOrNull(transactions);
    const transactionsOk = transactions.status === 200 && Array.isArray(txBody?.data) && typeof txBody?.meta?.has_more_pages === 'boolean';

    check(transactions, {'transactions response valid': () => transactionsOk});
    businessErrors.add(!transactionsOk);

    const accounts = http.get(`${API_URL}/accounts`, {headers, tags: {name: 'GET /accounts', workload: 'read'},});

    const accountBody = jsonOrNull(accounts);
    const accountsOk = accounts.status === 200 && Array.isArray(accountBody?.data);

    check(accounts, {'accounts response valid': () => accountsOk});
    businessErrors.add(!accountsOk);
}
