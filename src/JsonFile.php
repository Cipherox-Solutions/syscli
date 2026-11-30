<?php

declare(strict_types=1);

namespace Syscli;

use RuntimeException;

/** Reads and writes the *.config.json files, keeping the layout people edit by hand. */
final class JsonFile
{
    /** @return array<mixed> an empty array when the file does not exist */
    public static function read(string $path): array
    {
        if (!is_file($path)) {
            return [];
        }
        $decoded = json_decode((string) file_get_contents($path), true, 512, JSON_THROW_ON_ERROR);
        if (!is_array($decoded)) {
            throw new RuntimeException("$path must hold a JSON object");
        }
        return $decoded;
    }

    /** @param array<mixed> $content */
    public static function write(string $path, array $content, bool $everyLevelAsObject = false): void
    {
        $directory = dirname($path);
        if (!is_dir($directory) && !mkdir($directory, 0700, true)) {
            throw new RuntimeException("Could not create $directory");
        }
        $flags = JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR | ($everyLevelAsObject ? JSON_FORCE_OBJECT : 0);
        if (file_put_contents($path, json_encode($content, $flags) . "\n") === false) {
            throw new RuntimeException("Could not write $path");
        }
    }
}
