<?php

declare(strict_types=1);

namespace Syscli;

/** Runs one of the repository's PowerShell scripts; the scripts do the work on Windows. */
interface ScriptRunner
{
    /**
     * @param string $relativeScriptPath from the repository root, such as scripts/windows/run.ps1
     * @param array<string, string> $parameters passed as -Name value
     * @return int the script's exit code
     */
    public function run(string $relativeScriptPath, array $parameters = []): int;
}
