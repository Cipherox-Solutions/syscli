<?php

declare(strict_types=1);

namespace Syscli\Command;

final class ToolsCommand extends ScriptActionCommand
{
    public function summary(): string
    {
        return 'Clone and set up tools from config/tools.json';
    }

    public function usage(): array
    {
        return [
            'list' => 'what is configured and your answers',
            'setup' => 'ask for the directory and each tool, then set them up',
            'install [only=a,b]' => 'set up with your saved answers, or just the named tools',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'what is configured and your answers',
            'setup' => 'ask for the directory and each tool, then set them up',
            'install' => 'set up with your saved answers (only=a,b for some tools)',
        ];
    }

    protected function defaultAction(): string
    {
        return 'list';
    }

    protected function script(): string
    {
        return 'scripts/tools/run.ps1';
    }

    protected function passesOnly(): bool
    {
        return true;
    }
}
