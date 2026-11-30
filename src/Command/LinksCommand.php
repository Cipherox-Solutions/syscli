<?php

declare(strict_types=1);

namespace Syscli\Command;

final class LinksCommand extends ScriptActionCommand
{
    public function summary(): string
    {
        return 'Move folders off C: with junctions from links.config.json';
    }

    protected function actions(): array
    {
        return [
            'plan' => 'show what would move or link',
            'apply' => 'move folders and create the junctions',
        ];
    }

    protected function defaultAction(): string
    {
        return 'plan';
    }

    protected function script(): string
    {
        return 'links_config/apply.ps1';
    }
}
