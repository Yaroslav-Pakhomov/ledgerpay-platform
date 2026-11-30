<?php

declare(strict_types=1);

namespace App\Console\Commands\Performance;

use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Команда Artisan: EXPLAIN (ANALYZE, BUFFERS, VERBOSE) для whitelist SELECT.
 *
 * Отличается от db:explain: только предопределённые read-only запросы, транзакция READ ONLY,
 * statement_timeout / lock_timeout из config/performance.php, откат без изменений данных.
 * Требует config('performance.enabled'); в production отключена.
 *
 * Пример: `php artisan performance:explain transactions-latest`
 *
 * @see docs/performance/sql-explain.md
 * @see ExplainQueryCommand Команда db:explain с произвольным SQL (local/testing)
 */
#[Description('Безопасный EXPLAIN ANALYZE для заранее заданных SELECT-запросов.')]
#[Signature('performance:explain {queryName : Имя запроса из whitelist}')]
final class ExplainQueryCommand extends Command
{
    /**
     * Выполняет EXPLAIN ANALYZE для имени из {@see queries()}.
     *
     * @return int Command::SUCCESS|Command::FAILURE
     */
    public function handle(): int
    {
        if (app()->environment('production') || !config('performance.enabled')) {
            $this->error('Профилирование производительности отключено.');

            return self::FAILURE;
        }

        $queries   = $this->queries();
        $queryName = $this->argument('queryName');

        if (!is_string($queryName)) {
            $this->error('Некорректное имя запроса.');

            return self::FAILURE;
        }

        if (!array_key_exists($queryName, $queries)) {
            $this->error('Неизвестное имя запроса.');
            $this->line('Доступные запросы: ' . implode(', ', array_keys($queries)));

            return self::FAILURE;
        }

        try {
            $timeout     = (int) config('performance.explain_statement_timeout_ms', 5000);
            $lockTimeout = (int) config('performance.explain_lock_timeout_ms', 1000);
            $timeout     = max(100, min(30_000, $timeout));
            $lockTimeout = max(100, min(5_000, $lockTimeout));

            $connection = DB::connection();
            $connection->beginTransaction();

            try {
                $connection->statement('SET TRANSACTION READ ONLY');
                $connection->statement("SET LOCAL statement_timeout = '{$timeout}ms'");
                $connection->statement("SET LOCAL lock_timeout = '{$lockTimeout}ms'");

                $rows = $connection->select(
                    'EXPLAIN (ANALYZE, BUFFERS, VERBOSE, FORMAT TEXT) ' . $queries[$queryName],
                );

                foreach ($rows as $row) {
                    $this->line((string) $row->{'QUERY PLAN'});
                }
            } finally {
                $connection->rollBack();
            }
        } catch (Throwable $exception) {
            report($exception);
            $this->error('Ошибка EXPLAIN: ' . $exception->getMessage());

            return self::FAILURE;
        }

        return self::SUCCESS;
    }

    /**
     * Whitelist SQL для профилирования (только SELECT, с LIMIT).
     *
     * Ключи: transactions-latest, failed-transactions, ledger-by-account,
     * outbox-pending, inbox-pending, account-summary-read-model, transaction-summary-read-model.
     *
     * @return array<string, string> queryName => SQL
     */
    private function queries(): array
    {
        return [
            'transactions-latest' => <<<'SQL'
                SELECT id, uuid, status, created_at
                FROM transactions
                ORDER BY id DESC
                LIMIT 50
                SQL,

            'failed-transactions' => <<<'SQL'
                SELECT id, uuid, status, created_at
                FROM transactions
                WHERE status = 'failed'
                ORDER BY id DESC
                LIMIT 50
                SQL,

            'ledger-by-account' => <<<'SQL'
                SELECT id, transaction_id, account_id, amount
                FROM ledger_entries
                WHERE account_id = (
                    SELECT id FROM accounts ORDER BY id DESC LIMIT 1
                )
                ORDER BY id DESC
                LIMIT 50
                SQL,

            'outbox-pending' => <<<'SQL'
                SELECT id, status, created_at
                FROM outbox_messages
                WHERE status = 'pending'
                ORDER BY id
                LIMIT 100
                SQL,

            'inbox-pending' => <<<'SQL'
                SELECT id, status, available_at
                FROM inbox_messages
                WHERE status IN ('received', 'failed')
                ORDER BY id
                LIMIT 100
                SQL,

            'account-summary-read-model' => <<<'SQL'
                SELECT account_uuid, customer_uuid, balance, currency, updated_at
                FROM account_summary_read_models
                ORDER BY updated_at DESC
                LIMIT 50
                SQL,

            'transaction-summary-read-model' => <<<'SQL'
                SELECT transaction_uuid, type, status, amount, currency, transaction_created_at
                FROM transaction_summary_read_models
                ORDER BY transaction_created_at DESC
                LIMIT 50
                SQL,
        ];
    }
}
