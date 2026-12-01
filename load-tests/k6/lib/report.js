/**
 * @file Сводка k6 в JSON (stdout или RESULT_FILE).
 */

/**
 * Нормализованный отчёт для артефактов load-tests/results/.
 *
 * @param {object} data — объект summary из k6 handleSummary
 * @returns {{ timestamp: string, scenario: string, target: string, rate: string|null, duration: string|null, git_sha: string|null, metrics: object, thresholds: object }}
 */
export function buildReport(data) {
    return {
        timestamp : new Date().toISOString(),
        scenario  : __ENV.SCENARIO || 'unknown',
        target    : __ENV.BASE_URL || 'http://localhost:8080',
        rate      : __ENV.RATE || null,
        duration  : __ENV.DURATION || null,
        git_sha   : __ENV.GIT_SHA || null,
        metrics   : data.metrics,
        thresholds: data.root_group?.thresholds ?? {},
    };
}

/**
 * Обработчик k6 handleSummary: JSON в stdout или файл.
 *
 * @param {object} data
 * @returns {Record<string, string>}
 */
export function handleSummary(data) {
    const report = JSON.stringify(buildReport(data), null, 2);
    const file = __ENV.RESULT_FILE;

    if (file) {
        return {stdout: 'k6 summary written to result file.\n', [file]: report,};
    }

    return {stdout: report + '\n'};
}
