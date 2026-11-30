<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;
use Cipherox\PhpCli\UsageException;
use RuntimeException;
use Syscli\JsonFile;

final class WinCommand extends ScriptActionCommand
{
    private const CONFIG_FILE = 'config/windows.json';

    public function summary(): string
    {
        return 'Windows settings from config/windows.json';
    }

    public function usage(): array
    {
        return [
            'list' => 'modules and their on/off state',
            'plan [only=a,b]' => 'show what would change, changes nothing',
            'apply [only=a,b]' => 'apply config/windows.json (enabled on, disabled reverted)',
            'revert [only=a,b]' => 'restore the values from before cx_syscli',
            'enable <module>' => 'turn a module on in config/windows.json and apply it',
            'disable <module>' => 'turn a module off in config/windows.json and revert it',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'modules and their on/off state',
            'plan' => 'show what would change, changes nothing',
            'apply' => 'apply config/windows.json',
            'revert' => 'restore the values from before cx_syscli',
            'enable' => 'turn a module on and apply it',
            'disable' => 'turn a module off and revert it',
        ];
    }

    protected function defaultAction(): string
    {
        return 'list';
    }

    protected function script(): string
    {
        return 'scripts/windows/run.ps1';
    }

    protected function passesOnly(): bool
    {
        return true;
    }

    public function run(Input $input, Console $console): int
    {
        $action = $input->value('action');
        if ($action !== 'enable' && $action !== 'disable') {
            return $this->runScriptAction($action, $input);
        }
        $moduleName = $this->requireWord($input, $console, 1, 'module', "$action <module>");
        return $this->setModuleEnabled($moduleName, $action === 'enable', $console);
    }

    // Saves the switch, then applies or reverts just that module.
    private function setModuleEnabled(string $moduleName, bool $enabled, Console $console): int
    {
        $configPath = $this->repository->path(self::CONFIG_FILE);
        $configText = (string) file_get_contents($configPath);
        $modules = JsonFile::read($configPath)['modules'] ?? [];
        if (!is_array($modules) || !isset($modules[$moduleName])) {
            throw new UsageException("Unknown module '$moduleName'. Run: syscli win list");
        }

        // Edits the text in place so the hand-kept compact layout of the file survives.
        $enabledPattern = '/("' . preg_quote($moduleName, '/') . '"\s*:\s*\{\s*"enabled"\s*:\s*)(true|false)/';
        $updatedText = preg_replace($enabledPattern, '${1}' . ($enabled ? 'true' : 'false'), $configText, 1, $replacedCount);
        if ($updatedText === null || $replacedCount !== 1) {
            throw new RuntimeException(self::CONFIG_FILE . ": '$moduleName' must start with \"enabled\": true|false");
        }
        if (file_put_contents($configPath, $updatedText) === false) {
            throw new RuntimeException("Could not write $configPath");
        }

        $console->line("$moduleName " . ($enabled ? 'enabled' : 'disabled') . ' in ' . self::CONFIG_FILE . '.');
        return $this->scripts->run($this->script(), ['Action' => $enabled ? 'apply' : 'revert', 'Only' => $moduleName]);
    }
}
