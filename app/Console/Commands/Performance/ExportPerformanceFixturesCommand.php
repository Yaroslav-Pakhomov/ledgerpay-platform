<?php

declare(strict_types=1);

namespace App\Console\Commands\Performance;

use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\File;
use JsonException;
use RuntimeException;

/**
 * Команда Artisan: экспорт UUID счетов в load-tests/fixtures для k6.
 *
 * Читает accounts по customer_id без создания денег в обход домена.
 * Требует config('performance.enabled') и не работает в production.
 *
 * Опции: --customer-id (обяз.), --limit, --output (безопасное имя *.json в load-tests/fixtures).
 *
 * Пример: `php artisan performance:export-fixtures --customer-id=1 --limit=100 --output=accounts.json`
 *
 * @see docs/performance/load-testing.md
 */
#[Description('Экспорт UUID счетов из изолированной performance-БД.')]
#[Signature('performance:export-fixtures
    {--customer-id= : Customer ID}
    {--limit=100 : Maximum accounts to export}
    {--output=accounts.json : Filename inside load-tests/fixtures}')]
final class ExportPerformanceFixturesCommand extends Command
{
    /**
     * Экспортирует account UUID в JSON (generated_at, account_uuids).
     *
     * @return int Command::SUCCESS|Command::FAILURE
     *
     * @throws JsonException
     * @throws RuntimeException если каталог load-tests/fixtures недоступен
     */
    public function handle(): int
    {
        if (app()->environment('production') || !config('performance.enabled')) {
            $this->error('Инструменты performance отключены.');

            return self::FAILURE;
        }

        $customerId = filter_var($this->option('customer-id'), FILTER_VALIDATE_INT);

        if ($customerId === false || $customerId < 1) {
            $this->error('Укажите корректный --customer-id.');

            return self::FAILURE;
        }

        $limit = (int) $this->option('limit');
        $limit = min(
            max(1, $limit),
            (int) config('performance.max_fixture_accounts', 10_000),
        );

        $accounts = DB::table('accounts')
            ->where('customer_id', $customerId)
            ->orderBy('id')
            ->limit($limit)
            ->pluck('uuid')
            ->all();

        if ($accounts === []) {
            $this->error('Счета не найдены.');

            return self::FAILURE;
        }

        $filename = $this->option('output');

        if (!is_string($filename)) {
            $this->error('Имя выходного файла должно быть строковым именем.');

            return self::FAILURE;
        }

        if (!preg_match('/^[a-zA-Z0-9._-]+\.json$/', $filename)) {
            $this->error('Имя выходного файла должно быть безопасным JSON-именем.');

            return self::FAILURE;
        }

        $directory = realpath(base_path('load-tests/fixtures'));

        if ($directory === false) {
            throw new RuntimeException('Fixture directory does not exist.');
        }

        $destination = $directory . DIRECTORY_SEPARATOR . basename($filename);

        File::put(
            $destination,
            json_encode(
                [
                    'generated_at'  => now()->toISOString(),
                    'account_uuids' => $accounts,
                ],
                JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR,
            ),
        );

        $this->info(sprintf('Экспортировано UUID счетов: %d → %s', count($accounts), $destination));

        return self::SUCCESS;
    }
}
