<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;

final class DockerCommand extends ScriptActionCommand
{
    public function summary(): string
    {
        return 'Docker VM upkeep: reclaim page cache';
    }

    protected function actions(): array
    {
        return ['reclaim' => "give the Docker VM's page cache back to Windows"];
    }

    protected function script(): string
    {
        return 'scripts/system/docker_reclaim.ps1';
    }

    public function run(Input $input, Console $console): int
    {
        return $this->scripts->run($this->script());
    }
}
