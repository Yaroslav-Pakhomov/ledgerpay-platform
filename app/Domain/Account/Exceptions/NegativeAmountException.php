<?php

declare(strict_types=1);

namespace App\Domain\Account\Exceptions;

use App\Domain\Shared\Exceptions\IDomainRuleViolation;
use DomainException;

/**
 * Исключение бизнес-логики.
 *
 * Сумма операции должна быть больше нуля (в minor units).
 */
final class NegativeAmountException extends DomainException implements IDomainRuleViolation
{
    public function __construct()
    {
        parent::__construct('Сумма должна быть больше нуля.');
    }
}
