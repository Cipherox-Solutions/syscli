<?php

declare(strict_types=1);

namespace Syscli;

/** The syscli checkout: every config file and script is found from its root. */
final readonly class Repository
{
    public function __construct(public string $root)
    {
    }

    public function path(string $relativePath): string
    {
        return $this->root . DIRECTORY_SEPARATOR . str_replace(['/', '\\'], DIRECTORY_SEPARATOR, $relativePath);
    }
}
