<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Command;
use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;
use Syscli\ScriptRunner;

final class DoctorCommand extends Command
{
    public function __construct(private readonly ScriptRunner $scripts)
    {
    }

    public function summary(): string
    {
        return 'Health report: memory, page file, disks, Docker, crashes';
    }

    public function run(Input $input, Console $console): int
    {
        return $this->scripts->run('scripts/system/doctor.ps1');
    }
}
