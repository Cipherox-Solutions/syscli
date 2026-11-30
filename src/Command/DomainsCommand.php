<?php

declare(strict_types=1);

namespace Syscli\Command;

use Cipherox\PhpCli\Console;
use Cipherox\PhpCli\Input;
use Cipherox\PhpCli\UsageException;
use Syscli\JsonFile;

final class DomainsCommand extends ScriptActionCommand
{
    private const CONFIG_FILE = 'config/domains.json';

    public function summary(): string
    {
        return 'Local domains to ports from config/domains.json';
    }

    public function usage(): array
    {
        return [
            'list' => 'configured domains',
            'plan' => 'show what would change',
            'apply' => 'update the hosts file and the proxy',
            'containers' => 'running containers, their ports and networks',
            'add <domain> <port>' => 'to a published port, save and apply',
            'add <domain> <container:port>' => 'to a container on devnet, save and apply',
            'remove <domain>' => 'save and apply',
        ];
    }

    protected function actions(): array
    {
        return [
            'list' => 'configured domains',
            'plan' => 'show what would change',
            'apply' => 'update the hosts file and the proxy',
            'containers' => 'running containers, their ports and networks',
            'add' => 'map a domain to a port or container:port',
            'remove' => 'remove a domain',
        ];
    }

    protected function defaultAction(): string
    {
        return 'list';
    }

    protected function script(): string
    {
        return 'scripts/domains/apply.ps1';
    }

    public function run(Input $input, Console $console): int
    {
        $action = $input->value('action');
        if ($action === 'plan' || $action === 'apply') {
            return $this->runScriptAction($action, $input);
        }
        if ($action === 'containers') {
            passthru('docker ps --format "table {{.Names}}\t{{.Ports}}\t{{.Networks}}"', $exitCode);
            return $exitCode;
        }

        $configPath = $this->repository->path(self::CONFIG_FILE);
        $domains = $this->readDomains($configPath);
        if ($action === 'list') {
            foreach ($domains as $domain => $target) {
                $console->line("$domain -> $target");
            }
            return 0;
        }

        $domain = strtolower($this->requireWord($input, $console, 1, 'domain', "$action <domain>" . ($action === 'add' ? ' <port|container:port>' : '')));
        if ($action === 'add') {
            $target = $this->requireWord($input, $console, 2, 'port, or container:port', 'add <domain> <port|container:port>');
            $port = filter_var($target, FILTER_VALIDATE_INT);
            $domains[$domain] = $port === false ? $target : $port;
        } else {
            if (!isset($domains[$domain])) {
                throw new UsageException("Unknown domain '$domain'");
            }
            unset($domains[$domain]);
        }

        JsonFile::write($configPath, ['domains' => $domains === [] ? new \stdClass() : $domains]);
        return $this->scripts->run($this->script(), ['Action' => 'apply']);
    }

    /** @return array<string, int|string> domain => port or container:port */
    private function readDomains(string $configPath): array
    {
        $domains = JsonFile::read($configPath)['domains'] ?? [];
        if (!is_array($domains)) {
            throw new UsageException(self::CONFIG_FILE . ': "domains" must be an object');
        }
        /** @var array<string, int|string> $domains */
        return $domains;
    }
}
