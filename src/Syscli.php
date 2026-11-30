<?php

declare(strict_types=1);

namespace Syscli;

use Cipherox\PhpCli\Application;
use Cipherox\PhpCli\Terminal\SystemTerminal;
use Cipherox\PhpCli\Terminal\Terminal;
use Syscli\Command\AppSettingsCommand;
use Syscli\Command\DockerCommand;
use Syscli\Command\DoctorCommand;
use Syscli\Command\DomainsCommand;
use Syscli\Command\EnvCommand;
use Syscli\Command\LinksCommand;
use Syscli\Command\PackagesCommand;
use Syscli\Command\StartupCommand;
use Syscli\Command\ToolsCommand;
use Syscli\Command\WinCommand;

final class Syscli
{
    public static function application(string $repositoryRoot, ?ScriptRunner $scripts = null, Terminal $terminal = new SystemTerminal()): Application
    {
        $repository = new Repository($repositoryRoot);
        $scripts ??= new PowerShellScriptRunner($repository);

        return (new Application('syscli', '', $terminal))->add(
            new WinCommand($repository, $scripts),
            new EnvCommand($repository, $scripts),
            new DomainsCommand($repository, $scripts),
            new ToolsCommand($repository, $scripts),
            new PackagesCommand($repository, $scripts),
            new AppSettingsCommand($repository, $scripts),
            new LinksCommand($repository, $scripts),
            new StartupCommand($repository, $scripts),
            new DockerCommand($repository, $scripts),
            new DoctorCommand($scripts),
        );
    }
}
