<?php

declare(strict_types=1);

namespace Syscli\Tests;

use Syscli\ScriptRunner;

/** Records each script call instead of starting PowerShell. */
final class RecordingScriptRunner implements ScriptRunner
{
    /** @var list<array{script: string, parameters: array<string, string>}> */
    public array $calls = [];

    public function __construct(private readonly int $exitCode = 0)
    {
    }

    public function run(string $relativeScriptPath, array $parameters = []): int
    {
        $this->calls[] = ['script' => $relativeScriptPath, 'parameters' => $parameters];
        return $this->exitCode;
    }
}
