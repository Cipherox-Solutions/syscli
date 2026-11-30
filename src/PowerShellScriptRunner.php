<?php

declare(strict_types=1);

namespace Syscli;

final readonly class PowerShellScriptRunner implements ScriptRunner
{
    public function __construct(private Repository $repository)
    {
    }

    // Parameters are names from this CLI; variable values travel through the JSON config, not the command line.
    public function run(string $relativeScriptPath, array $parameters = []): int
    {
        $command = 'powershell -NoProfile -ExecutionPolicy Bypass -File ' . escapeshellarg($this->repository->path($relativeScriptPath));
        foreach ($parameters as $name => $value) {
            $command .= " -$name " . escapeshellarg($value);
        }
        passthru($command, $exitCode);
        return $exitCode;
    }
}
