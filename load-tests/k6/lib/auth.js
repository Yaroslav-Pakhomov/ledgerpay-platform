/**
 * @file Получение Bearer-токена для сценариев с auth:sanctum.
 *
 * Порядок:
 * 1. __ENV.API_TOKEN (без HTTP login — предпочтительно под нагрузкой)
 * 2. Кэш на VU после успешного POST /api/v1/auth/login
 *
 * Login использует EMAIL/PASSWORD или демо seed (см. README).
 * throttle:auth — 10 req/min на email|IP; при многих VU только API_TOKEN.
 */

import http from 'k6/http';
import {API_URL, jsonOrNull, requestHeaders} from './config.js';

/** @type {string|null} Токен, кэшированный на текущем VU. */
let cachedToken = null;

/**
 * Bearer-токен для Authorization.
 *
 * @returns {string}
 * @throws {Error} HTTP login не 200 или нет access_token в теле
 */
export function accessToken() {
    const staticToken = __ENV.API_TOKEN;

    if (staticToken) {
        return staticToken;
    }

    if (cachedToken) {
        return cachedToken;
    }

    // Demo seed credentials (see README); override via EMAIL/PASSWORD or set API_TOKEN.
    const email = __ENV.EMAIL || 'alice@ledgerpay.test';
    const password = __ENV.PASSWORD || 'StrongPassword123!';

    const response = http.post(
        `${API_URL}/auth/login`,
        JSON.stringify({email, password, device_name: 'ledgerpay-k6',}),
        {
            headers: requestHeaders(),
            tags   : {name: 'POST /auth/login', workload: 'setup'},
        },
    );

    if (response.status !== 200) {
        throw new Error(`Authentication failed: HTTP ${response.status}`);
    }

    const body = jsonOrNull(response);
    const token = body?.access_token ?? body?.data?.access_token ?? body?.token ?? body?.data?.token;

    if (typeof token !== 'string' || token.length === 0) {
        throw new Error('Login response does not contain a supported token field');
    }

    cachedToken = token;

    return cachedToken;
}
