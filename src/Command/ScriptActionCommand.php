<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Argument;
use Cipherox\PhpCli\Command;
use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;
use Cipherox\PhpCli\UsageException;
use Syscli\Repository;
use Syscli\ScriptRunner;

/**
 * A command whose first word is an action handed to one PowerShell script as -Action,
 * with only=a,b passed on as -Only. Commands with actions of their own override run().
 */
abstract class ScriptActionCommand extends Command
{
    public function __construct(
        protected readonly Repository $repository,
        protected readonly ScriptRunner $scripts,
    ) {
    }

    /** @return array<string, string> action => what it does */
    abstract protected function actions(): array;

    /** The script that runs the actions, from the repository root. */
    abstract protected function script(): string;

    /** The action when none is given; null makes it required. */
    protected function defaultAction(): ?string
    {
        return null;
    }

    /** Whether the script takes only=a,b as -Only. */
    protected function passesOnly(): bool
    {
        return false;
    }

    public function arguments(): array
    {
        $action = Argument::choice('action', $this->actions(), 'what to do')->atPosition(0);
        return [$this->defaultAction() === null ? $action : $action->withDefault($this->defaultAction())];
    }

    public function run(Input $input, Console $console): int
    {
        return $this->runScriptAction($input->value('action'), $input);
    }

    /** A word after the action, such as the module in `win enable <module>`: asked when missing and interactive. */
    protected function requireWord(Input $input, Console $console, int $position, string $question, string $usage): string
    {
        $word = $input->positional($position);
        if ($word !== null && $word !== '') {
            return $word;
        }
        if (!$console->isInteractive()) {
            throw new UsageException("Usage: syscli {$this->name()} $usage");
        }
        return $console->ask($question);
    }

    protected function runScriptAction(string $action, Input $input): int
    {
        $parameters = ['Action' => $action];
        $only = $input->option('only');
        if ($this->passesOnly() && $only !== null) {
            $parameters['Only'] = $only;
        }
        return $this->scripts->run($this->script(), $parameters);
    }
}
