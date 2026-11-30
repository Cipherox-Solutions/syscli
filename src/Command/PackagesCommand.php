<?php

declare(strict_types=1);

namespace Syscli\Command;

final class PackagesCommand extends ScriptActionCommand
{
    public function summary(): string
    {
        return 'Apps and CLI tools from config/packages.json';
    }

    public function usage(): array
    {
        return [
            'list' => 'groups and their packages',
            'plan' => 'what is missing from this machine',
            'install' => 'install what is missing, for groups that are on',
            'install only="AI CLIs"' => 'install one group, even if it is off',
            'scan' => 'installed tools that are not in the config yet',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'groups and their packages',
            'plan' => 'what is missing from this machine',
            'scan' => 'installed tools that are not in the config yet',
            'install' => 'install what is missing (only="Group A,Group B" for some groups)',
        ];
    }

    protected function defaultAction(): string
    {
        return 'plan';
    }

    protected function script(): string
    {
        return 'scripts/packages/apply.ps1';
    }

    protected function passesOnly(): bool
    {
        return true;
    }
}
