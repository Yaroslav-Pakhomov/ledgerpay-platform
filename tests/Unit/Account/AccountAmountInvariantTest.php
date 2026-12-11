<?php

declare(strict_types=1);

namespace Tests\Unit\Account;

use App\Domain\Account\Enums\AccountStatus;
use App\Domain\Account\Exceptions\NegativeAmountException;
use App\Domain\Account\Models\Account;
use Tests\TestCase;

/**
 * Инварианты суммы в {@see Account::credit()} и {@see Account::debit()}.
 */
final class AccountAmountInvariantTest extends TestCase
{
    public function test_credit_rejects_zero_amount(): void
    {
        $account = $this->activeAccount(balance: 1000);

        $this->expectException(NegativeAmountException::class);
        $this->expectExceptionMessage('Сумма должна быть больше нуля.');

        $account->credit(0, 'USD');
    }

    public function test_credit_rejects_negative_amount(): void
    {
        $account = $this->activeAccount(balance: 1000);

        $this->expectException(NegativeAmountException::class);

        $account->credit(-1, 'USD');
    }

    public function test_debit_rejects_non_positive_amount_without_changing_balance(): void
    {
        $account = $this->activeAccount(balance: 5000);

        try {
            $account->debit(0, 'USD');
            $this->fail('Expected NegativeAmountException.');
        } catch (NegativeAmountException) {
            // expected
        }

        $this->assertSame(5000, $account->balance);

        $this->expectException(NegativeAmountException::class);

        $account->debit(-100, 'USD');
    }

    public function test_debit_rejects_zero_amount_and_keeps_balance(): void
    {
        $account = $this->activeAccount(balance: 5000);

        try {
            $account->debit(0, 'USD');
            $this->fail('Expected NegativeAmountException.');
        } catch (NegativeAmountException) {
            $this->assertSame(5000, $account->balance);
        }
    }

    public function test_debit_rejects_negative_amount(): void
    {
        $account = $this->activeAccount(balance: 5000);

        $this->expectException(NegativeAmountException::class);

        $account->debit(-100, 'USD');
    }

    public function test_credit_increases_balance_for_positive_amount(): void
    {
        $account = $this->activeAccount(balance: 100);

        $account->credit(250, 'USD');

        $this->assertSame(350, $account->balance);
    }

    private function activeAccount(int $balance): Account
    {
        return Account::factory()->make([
            'currency' => 'USD',
            'balance'  => $balance,
            'status'   => AccountStatus::Active,
        ]);
    }
}
