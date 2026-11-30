<?php

declare(strict_types=1);

namespace Syscli\Command;

final class AppSettingsCommand extends ScriptActionCommand
{
    public function name(): string
    {
        return 'appsettings';
    }

    public function summary(): string
    {
        return 'App settings kept in git, from config/app-settings.json';
    }

    protected function actions(): array
    {
        return [
            'list' => 'files that are managed',
            'plan' => 'what apply would overwrite on this machine',
            'capture' => 'copy settings from this machine into the repo',
            'apply' => 'copy settings from the repo onto this machine',
        ];
    }

    protected function defaultAction(): string
    {
        return 'plan';
    }

    protected function script(): string
    {
        return 'scripts/app-settings/apply.ps1';
    }
}
