/**
 * @file Общая конфигурация k6-сценариев LedgerPay (env, URL, хелперы).
 *
 * Источник env: __ENV (docker compose / -e). Compose задаёт BASE_URL для Sail-сети.
 */

/**
 * Базовый URL приложения без завершающего /. @type {string}
 */
export const BASE_URL = (__ENV.BASE_URL || 'http://localhost:8080').replace(/\/$/, '');

/**
 * Префикс API v1. @type {string}
 */
export const API_URL = `${BASE_URL}/api/v1`;

/** Итераций в секунду (constant-arrival-rate). @type {number} */
export const RATE = Number(__ENV.RATE || 10);

/** Длительность сценария (k6 duration string). @type {string} */
export const DURATION = __ENV.DURATION || '1m';

/** @type {number} */
export const PRE_ALLOCATED_VUS = Number(__ENV.PRE_ALLOCATED_VUS || 20);
/** @type {number} */
export const MAX_VUS = Number(__ENV.MAX_VUS || 100);

/** Порог p95 для read-сценариев (мс). @type {number} */
export const READ_P95_MS = Number(__ENV.READ_P95_MS || 500);
/** Порог p95 для write-сценариев (мс). @type {number} */
export const WRITE_P95_MS = Number(__ENV.WRITE_P95_MS || 1000);

/**
 * Заголовки JSON API; при token — Authorization Bearer.
 *
 * @param {string|null} [token=null]
 * @returns {Record<string, string>}
 */
export function requestHeaders(token = null) {
    const headers = {
        Accept        : 'application/json',
        'Content-Type': 'application/json',
    };

    if (token) {
        headers.Authorization = `Bearer ${token}`;
    }

    return headers;
}

/**
 * Безопасный разбор JSON ответа k6.
 *
 * @param {import('k6/http').RefinedResponse<any>} response
 * @returns {object|null}
 */
export function jsonOrNull(response) {
    try {
        return response.json();
    } catch (_) {
        return null;
    }
}

/**
 * Обязательная переменная окружения.
 *
 * @param {string} name — имя переменной в __ENV
 * @returns {string}
 * @throws {Error} если переменная пуста
 */
export function requireEnv(name) {
    const value = __ENV[name];

    if (!value) {
        throw new Error(`Missing required environment variable: ${name}`);
    }

    return value;
}
