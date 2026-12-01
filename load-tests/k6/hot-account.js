/**
 * @file Конкурентные deposit на один счёт (hot account).
 *
 * Цель: блокировки/очередь на одном account_id при высоком RATE.
 *
 * Обязательные env:
 * - HOT_ACCOUNT_UUID
 *
 * Опционально: API_TOKEN, RATE (default 20), DURATION, AMOUNT, CURRENCY, RUN_ID.
 * Horizon должен быть запущен для обработки deposit.
 *
 * Laravel: PERFORMANCE_TOOLING_ENABLED + PERFORMANCE_RELAXED_RATE_LIMITS (иначе 429 на money-movement).
 *
 * @see ../../../docs/performance/load-testing.md
 */

import http from 'k6/http';
import {check} from 'k6';
import {Rate} from 'k6/metrics';
import {API_URL, jsonOrNull, requestHeaders, requireEnv} from './lib/config.js';
import {accessToken} from './lib/auth.js';
import {handleSummary} from './lib/report.js';

export {handleSummary};

/** Ошибки приёма на hot-счёт. */
const errors = new Rate('hot_account_errors');

/** Сценарий hot_account и пороги. */
export const options = {
    scenarios : {
        hot_account: {
            executor       : 'constant-arrival-rate',
            rate           : Number(__ENV.RATE || 20),
            timeUnit       : '1s',
            duration       : __ENV.DURATION || '1m',
            preAllocatedVUs: 30,
            maxVUs         : 200,
        },
    },
    thresholds: {
        hot_account_errors: ['rate<0.02'],
        dropped_iterations: ['count<1'],
    },
};

/** Одна итерация: deposit с Idempotency-Key hot-{RUN_ID}-{VU}-{ITER}. */
export default function () {
    const token = accessToken();
    const target = requireEnv('HOT_ACCOUNT_UUID');
    const amount = Number(__ENV.AMOUNT || 1000);
    const currency = __ENV.CURRENCY || 'USD';

    const response = http.post(
        `${API_URL}/transactions/deposit`,
        JSON.stringify({target_account_uuid: target, amount, currency,}),
        {
            headers: {
                ...requestHeaders(token),
                'Idempotency-Key': `hot-${__ENV.RUN_ID || 'local'}-${__VU}-${__ITER}`,
            },
            tags   : {name: 'POST /transactions/deposit', workload: 'hot-account'},
        },
    );

    const body = jsonOrNull(response);
    const ok = [200, 201].includes(response.status) && Boolean(body?.data?.uuid);

    check(response, {'accepted on hot account': () => ok});
    errors.add(!ok);
}
