/**
 * @file Нагрузка на приём HTTP deposit (не полный путь ledger/очередь).
 *
 * Исполнитель: constant-arrival-rate.
 * На каждый запрос: уникальный Idempotency-Key (k6-{RUN_ID}-{VU}-{ITER}).
 *
 * Обязательные env:
 * - TARGET_ACCOUNT_UUID — UUID счёта зачисления
 *
 * Опционально: API_TOKEN, RATE, DURATION, AMOUNT (minor units), CURRENCY, RUN_ID.
 *
 * Laravel: PERFORMANCE_TOOLING_ENABLED + PERFORMANCE_RELAXED_RATE_LIMITS (иначе 429 на money-movement).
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
    requestHeaders,
    requireEnv,
    WRITE_P95_MS,
} from './lib/config.js';
import {accessToken} from './lib/auth.js';
import {handleSummary} from './lib/report.js';

export {handleSummary};

/** Доля непринятых deposit (не 200/201 или нет data.uuid). */
const acceptanceErrors = new Rate('acceptance_errors');
const runId = __ENV.RUN_ID || 'local';

/** Сценарий deposits и пороги. */
export const options = {
    scenarios : {
        deposits: {
            executor       : 'constant-arrival-rate',
            rate           : RATE,
            timeUnit       : '1s',
            duration       : DURATION,
            preAllocatedVUs: PRE_ALLOCATED_VUS,
            maxVUs         : MAX_VUS,
        },
    },
    thresholds: {
        'http_req_duration{workload:money}': [`p(95)<${WRITE_P95_MS}`, 'p(99)<2000'],
        acceptance_errors                  : ['rate<0.01'],
        dropped_iterations                 : ['count<1'],
    },
};

/** Одна итерация: POST /transactions/deposit. */
export default function () {
    const token = accessToken();
    const accountUuid = requireEnv('TARGET_ACCOUNT_UUID');
    const amount = Number(__ENV.AMOUNT || 1000);
    const currency = __ENV.CURRENCY || 'USD';

    const idempotencyKey = ['k6', runId, __VU, __ITER].join('-');

    const response = http.post(
        `${API_URL}/transactions/deposit`,
        JSON.stringify({target_account_uuid: accountUuid, amount, currency,}),
        {
            headers: {
                ...requestHeaders(token),
                'Idempotency-Key': idempotencyKey,
            },
            tags   : {name: 'POST /transactions/deposit', workload: 'money'},
        },
    );

    const body = jsonOrNull(response);
    const accepted = [200, 201].includes(response.status) && Boolean(body?.data?.uuid);

    check(response, {'deposit accepted': () => accepted});
    acceptanceErrors.add(!accepted);
}
