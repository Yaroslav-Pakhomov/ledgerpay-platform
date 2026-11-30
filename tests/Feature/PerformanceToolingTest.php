<?php

declare(strict_types=1);

namespace Tests\Feature;

use Illuminate\Testing\PendingCommand;
use Tests\TestCase;

final class PerformanceToolingTest extends TestCase
{
    public function test_explain_rejects_unknown_query(): void
    {
        config()->set('performance.enabled', true);

        $pending = $this->artisan('performance:explain', ['queryName' => 'unknown-query']);

        self::assertInstanceOf(PendingCommand::class, $pending);

        $pending
            ->expectsOutput('Неизвестное имя запроса.')
            ->assertFailed();
    }

    public function test_explain_is_disabled_by_default(): void
    {
        config()->set('performance.enabled', false);

        $pending = $this->artisan('performance:explain', ['queryName' => 'transactions-latest']);

        self::assertInstanceOf(PendingCommand::class, $pending);

        $pending
            ->expectsOutput('Профилирование производительности отключено.')
            ->assertFailed();
    }

    public function test_fixture_export_requires_customer_id(): void
    {
        config()->set('performance.enabled', true);

        $pending = $this->artisan('performance:export-fixtures');

        self::assertInstanceOf(PendingCommand::class, $pending);

        $pending->assertFailed();
    }

    public function test_k6_scenarios_exist(): void
    {
        foreach (['smoke.js', 'api-read.js', 'money-movement.js', 'hot-account.js'] as $file) {
            $this->assertFileExists(base_path('load-tests/k6/' . $file));
        }
    }

    public function test_performance_docs_exist(): void
    {
        foreach (
            ['load-testing.md', 'sql-explain.md', 'checklist.md', 'benchmark-template.md'] as $file
        ) {
            $this->assertFileExists(base_path('docs/performance/' . $file));
        }
    }
}
