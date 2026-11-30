<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;

final class StartupCommand extends ScriptActionCommand
{
    public function summary(): string
    {
        return 'Programs that start at login';
    }

    public function usage(): array
    {
        return [
            'list' => 'programs that start at login, on or off',
            'disable <name>' => 'stop one starting, without deleting it',
            'enable <name>' => 'let it start again',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'programs that start at login, on or off',
            'disable' => 'stop one starting, without deleting it',
            'enable' => 'let it start again',
        ];
    }

    protected function defaultAction(): string
    {
        return 'list';
    }

    protected function script(): string
    {
        return 'scripts/system/startup.ps1';
    }

    public function run(Input $input, Console $console): int
    {
        $action = $input->value('action');
        if ($action === 'list') {
            return $this->scripts->run($this->script());
        }
        $programName = $this->requireWord($input, $console, 1, 'program name', "$action <name>");
        return $this->scripts->run($this->script(), ['Action' => $action, 'Name' => $programName]);
    }
}
