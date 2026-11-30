<?php

declare(strict_types=1);
use App\Providers\AppServiceProvider;

/**
 * Настройки изолированного performance-окружения (k6, fixtures, EXPLAIN).
 *
 * Только для local/testing: Artisan `performance:*` дополнительно блокируется в production.
 *
 * PERFORMANCE_TOOLING_ENABLED — разрешает performance:export-fixtures и performance:explain.
 * PERFORMANCE_RELAXED_RATE_LIMITS — только вместе с enabled=true; поднимает лимиты
 * {@see AppServiceProvider::configureRateLimiting()} для api-global и money-movement
 * (throttle:auth не ослабляется).
 *
 * @see docs/performance/load-testing.md
 */
return [
    'enabled' => env('PERFORMANCE_TOOLING_ENABLED', false),

    'relaxed_rate_limits' => env('PERFORMANCE_RELAXED_RATE_LIMITS', false),

    'rate_limits' => [
        'api_global_per_minute'     => (int) env('PERFORMANCE_API_GLOBAL_PER_MINUTE', 6000),
        'money_movement_per_minute' => (int) env('PERFORMANCE_MONEY_PER_MINUTE', 600),
        'money_movement_per_hour'   => (int) env('PERFORMANCE_MONEY_PER_HOUR', 50000),
    ],

    'max_fixture_accounts' => 10_000,

    'explain_statement_timeout_ms' => 5000,
    'explain_lock_timeout_ms'      => 1000,
];
