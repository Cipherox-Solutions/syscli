<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Argument;
use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;
use Cipherox\PhpCli\UsageException;
use Syscli\JsonFile;

final class EnvCommand extends ScriptActionCommand
{
    private const SHARED_CONFIG_FILE = 'config/env.json';
    private const SECRET_CONFIG_FILE = '.local/env.json';

    public function summary(): string
    {
        return 'Environment variables from config/env.json';
    }

    public function usage(): array
    {
        return [
            'list' => 'configured variables, secrets masked',
            'plan' => 'show what would change',
            'apply' => 'apply the config to Windows',
            'set NAME=VALUE [scope=machine] [secret=y]' => 'save and apply; secrets go to .local/env.json',
            'unset NAME [scope=machine]' => 'remove from config and Windows',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'configured variables, secrets masked',
            'plan' => 'show what would change',
            'apply' => 'apply the config to Windows',
            'set' => 'save NAME=VALUE and apply',
            'unset' => 'remove a variable from config and Windows',
        ];
    }

    protected function defaultAction(): string
    {
        return 'list';
    }

    protected function script(): string
    {
        return 'scripts/env/apply.ps1';
    }

    public function arguments(): array
    {
        return [
            ...parent::arguments(),
            Argument::choice('scope', ['user' => 'this account', 'machine' => 'every account, needs administrator'], 'where the variable lives')->withDefault('user')->onlyWhen('action', 'set', 'unset'),
            Argument::confirm('secret', 'keep the value in .local/env.json, out of git')->withDefault(false)->onlyWhen('action', 'set'),
        ];
    }

    public function run(Input $input, Console $console): int
    {
        $scope = $input->value('scope');
        return match ($input->value('action')) {
            'list' => $this->listVariables($console),
            'set' => $this->setVariables($input, $console, $scope, $input->flag('secret')),
            'unset' => $this->unsetVariable($this->requireWord($input, $console, 1, 'variable name', 'unset NAME [scope=machine]'), $scope),
            default => $this->runScriptAction($input->value('action'), $input),
        };
    }

    private function listVariables(Console $console): int
    {
        foreach ([self::SHARED_CONFIG_FILE => false, self::SECRET_CONFIG_FILE => true] as $file => $isSecret) {
            foreach ($this->readConfig($file) as $scope => $section) {
                foreach ($this->sectionVariables($section) as $name => $value) {
                    $console->line("$scope  $name=" . ($isSecret ? '********' : $value));
                }
                foreach ($this->sectionPath($section) as $entry) {
                    $console->line("$scope  PATH+ $entry");
                }
            }
        }
        return 0;
    }

    private function setVariables(Input $input, Console $console, string $scope, bool $isSecret): int
    {
        $variables = $input->undeclaredOptions();
        if ($variables === []) {
            if (!$console->isInteractive()) {
                throw new UsageException('Usage: syscli env set NAME=VALUE [scope=machine] [secret=y]');
            }
            $variables = [$console->ask('variable name') => $console->ask('value')];
        }
        $file = $isSecret ? self::SECRET_CONFIG_FILE : self::SHARED_CONFIG_FILE;
        $config = $this->readConfig($file);
        foreach ($variables as $name => $value) {
            $config[$scope]['vars'][$name] = $value;
        }
        $this->writeConfig($file, $config);
        return $this->scripts->run($this->script(), ['Action' => 'apply']);
    }

    private function unsetVariable(string $name, string $scope): int
    {
        foreach ([self::SHARED_CONFIG_FILE, self::SECRET_CONFIG_FILE] as $file) {
            $config = $this->readConfig($file);
            if (!isset($config[$scope]['vars'][$name])) {
                continue;
            }
            unset($config[$scope]['vars'][$name]);
            $this->writeConfig($file, $config);
        }
        return $this->scripts->run($this->script(), ['Action' => 'remove', 'Name' => $name, 'Scope' => $scope]);
    }

    /** @return array<string, array{vars?: array<string, string>, path?: list<string>}> */
    private function readConfig(string $file): array
    {
        /** @var array<string, array{vars?: array<string, string>, path?: list<string>}> */
        return JsonFile::read($this->repository->path($file));
    }

    /** @param array<string, array{vars?: array<string, string>, path?: list<string>}> $config */
    private function writeConfig(string $file, array $config): void
    {
        // An empty vars map must stay {} in JSON; the shared file also holds path lists, so it cannot force objects everywhere.
        foreach ($config as $scope => $section) {
            if (($section['vars'] ?? null) === []) {
                $config[$scope]['vars'] = new \stdClass();
            }
        }
        JsonFile::write($this->repository->path($file), $config, $file === self::SECRET_CONFIG_FILE);
    }

    /**
     * @param array{vars?: array<string, string>, path?: list<string>} $section
     * @return array<string, string>
     */
    private function sectionVariables(array $section): array
    {
        return $section['vars'] ?? [];
    }

    /**
     * @param array{vars?: array<string, string>, path?: list<string>} $section
     * @return list<string>
     */
    private function sectionPath(array $section): array
    {
        return $section['path'] ?? [];
    }
}
