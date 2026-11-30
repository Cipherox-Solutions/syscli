<?php

declare(strict_types=1);

namespace Syscli\Tests;

use Cipherox\PhpCli\Application;
use Cipherox\PhpCli\Testing\ScriptedTerminal;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\TestCase;
use Syscli\Syscli;

final class SyscliTest extends TestCase
{
    private string $repositoryRoot;
    private RecordingScriptRunner $scripts;
    private ScriptedTerminal $terminal;

    protected function setUp(): void
    {
        $this->repositoryRoot = sys_get_temp_dir() . DIRECTORY_SEPARATOR . 'syscli_test_' . bin2hex(random_bytes(6));
        mkdir($this->repositoryRoot . DIRECTORY_SEPARATOR . 'config', 0777, true);
        file_put_contents($this->path('config/windows.json'), <<<'JSON'
            {
                "modules": {
                    "page_file":     { "enabled": true, "drives": ["E"] },
                    "telemetry_off": { "enabled": false }
                }
            }

            JSON);
        file_put_contents($this->path('config/env.json'), json_encode([
            'user' => ['vars' => ['TEMP' => 'D:\\Temp'], 'path' => ['%APPDATA%\\npm']],
            'machine' => ['vars' => new \stdClass(), 'path' => []],
        ], JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES));
        file_put_contents($this->path('config/domains.json'), '{ "domains": { "app.local": 8080 } }');
        $this->scripts = new RecordingScriptRunner();
        $this->terminal = ScriptedTerminal::nonInteractive();
    }

    protected function tearDown(): void
    {
        $this->removeDirectory($this->repositoryRoot);
    }

    /** @return iterable<string, array{list<string>, string, array<string, string>}> */
    public static function scriptCalls(): iterable
    {
        yield 'win default' => [['win'], 'scripts/windows/run.ps1', ['Action' => 'list']];
        yield 'win plan only' => [['win', 'plan', 'only=page_file,telemetry_off'], 'scripts/windows/run.ps1', ['Action' => 'plan', 'Only' => 'page_file,telemetry_off']];
        yield 'env plan' => [['env', 'plan'], 'scripts/env/apply.ps1', ['Action' => 'plan']];
        yield 'domains apply' => [['domains', 'apply'], 'scripts/domains/apply.ps1', ['Action' => 'apply']];
        yield 'tools install only' => [['tools', 'install', 'only=devtool'], 'scripts/tools/run.ps1', ['Action' => 'install', 'Only' => 'devtool']];
        yield 'packages default' => [['packages'], 'scripts/packages/apply.ps1', ['Action' => 'plan']];
        yield 'packages install one group' => [['packages', 'install', 'only=AI CLIs'], 'scripts/packages/apply.ps1', ['Action' => 'install', 'Only' => 'AI CLIs']];
        yield 'appsettings default' => [['appsettings'], 'scripts/app-settings/apply.ps1', ['Action' => 'plan']];
        yield 'links apply ignores only' => [['links', 'apply', 'only=x'], 'scripts/links/apply.ps1', ['Action' => 'apply']];
        yield 'startup list' => [['startup'], 'scripts/system/startup.ps1', []];
        yield 'startup disable' => [['startup', 'disable', 'OneDrive'], 'scripts/system/startup.ps1', ['Action' => 'disable', 'Name' => 'OneDrive']];
        yield 'docker reclaim' => [['docker', 'reclaim'], 'scripts/system/docker_reclaim.ps1', []];
        yield 'doctor' => [['doctor'], 'scripts/system/doctor.ps1', []];
    }

    /**
     * @param list<string> $arguments
     * @param array<string, string> $parameters
     */
    #[DataProvider('scriptCalls')]
    public function testCommandRunsItsScript(array $arguments, string $script, array $parameters): void
    {
        self::assertSame(0, $this->runSyscli(...$arguments));
        self::assertSame([['script' => $script, 'parameters' => $parameters]], $this->scripts->calls);
    }

    public function testScriptExitCodeIsPassedOn(): void
    {
        $this->scripts = new RecordingScriptRunner(3);

        self::assertSame(3, $this->runSyscli('win', 'apply'));
    }

    public function testUnknownActionIsAUsageError(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('win', 'bogus'));
        self::assertSame([], $this->scripts->calls);
        self::assertStringContainsString('action must be one of: list, plan, apply, revert, enable, disable', $this->terminal->errorOutput());
    }

    public function testDockerNeedsItsAction(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('docker'));
        self::assertSame([], $this->scripts->calls);
    }

    public function testWinDisableSwitchesTheModuleInPlaceAndRevertsIt(): void
    {
        self::assertSame(0, $this->runSyscli('win', 'disable', 'page_file'));

        $config = (string) file_get_contents($this->path('config/windows.json'));
        self::assertStringContainsString('"page_file":     { "enabled": false, "drives": ["E"] }', $config);
        self::assertStringContainsString('"telemetry_off": { "enabled": false }', $config);
        self::assertSame([['script' => 'scripts/windows/run.ps1', 'parameters' => ['Action' => 'revert', 'Only' => 'page_file']]], $this->scripts->calls);
    }

    public function testWinEnableOfAnUnknownModuleChangesNothing(): void
    {
        $before = file_get_contents($this->path('config/windows.json'));

        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('win', 'enable', 'nope'));
        self::assertSame($before, file_get_contents($this->path('config/windows.json')));
        self::assertSame([], $this->scripts->calls);
    }

    public function testWinEnableWithoutAModuleIsAUsageError(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('win', 'enable'));
        self::assertStringContainsString('Usage: syscli win enable <module>', $this->terminal->errorOutput());
    }

    public function testEnvSetSavesSharedVariablesAndApplies(): void
    {
        self::assertSame(0, $this->runSyscli('env', 'set', 'PIP_CACHE_DIR=D:\\cache\\pip', 'scope=machine'));

        self::assertSame(['PIP_CACHE_DIR' => 'D:\\cache\\pip'], $this->readJson('config/env.json')['machine']['vars'] ?? null);
        self::assertSame(['TEMP' => 'D:\\Temp'], $this->readJson('config/env.json')['user']['vars'] ?? null);
        self::assertSame([['script' => 'scripts/env/apply.ps1', 'parameters' => ['Action' => 'apply']]], $this->scripts->calls);
    }

    public function testEnvSetSecretGoesToLocalAndListMasksIt(): void
    {
        self::assertSame(0, $this->runSyscli('env', 'set', 'API_TOKEN=abc123', '--secret'));
        self::assertSame(['user' => ['vars' => ['API_TOKEN' => 'abc123']]], $this->readJson('.local/env.json'));
        self::assertSame(['TEMP' => 'D:\\Temp'], $this->readJson('config/env.json')['user']['vars'] ?? null);

        self::assertSame(0, $this->runSyscli('env', 'list'));
        self::assertStringContainsString("user  TEMP=D:\\Temp\nuser  PATH+ %APPDATA%\\npm\nuser  API_TOKEN=********\n", $this->terminal->output());
        self::assertStringNotContainsString('abc123', $this->terminal->output());
    }

    public function testEnvUnsetKeepsAnEmptyMapAsAnObject(): void
    {
        self::assertSame(0, $this->runSyscli('env', 'unset', 'TEMP'));

        self::assertStringContainsString('"vars": {}', (string) file_get_contents($this->path('config/env.json')));
        self::assertSame([['script' => 'scripts/env/apply.ps1', 'parameters' => ['Action' => 'remove', 'Name' => 'TEMP', 'Scope' => 'user']]], $this->scripts->calls);
    }

    public function testEnvSetWithoutVariablesIsAUsageError(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('env', 'set', 'scope=machine'));
        self::assertSame([], $this->scripts->calls);
    }

    public function testEnvRejectsAnUnknownScope(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('env', 'set', 'A=1', 'scope=system'));
        self::assertStringContainsString('scope must be one of: user, machine', $this->terminal->errorOutput());
    }

    public function testDomainsAddAndRemove(): void
    {
        self::assertSame(0, $this->runSyscli('domains', 'add', 'Board.Local', 'board:1111'));
        self::assertSame(0, $this->runSyscli('domains', 'add', 'api.local', '9000'));
        self::assertSame(['domains' => ['app.local' => 8080, 'board.local' => 'board:1111', 'api.local' => 9000]], $this->readJson('config/domains.json'));

        foreach (['app.local', 'board.local', 'api.local'] as $domain) {
            self::assertSame(0, $this->runSyscli('domains', 'remove', $domain));
        }
        self::assertSame("{\n    \"domains\": {}\n}\n", file_get_contents($this->path('config/domains.json')));
        self::assertCount(5, $this->scripts->calls);
    }

    public function testDomainsRemoveOfAnUnknownDomainIsAUsageError(): void
    {
        self::assertSame(Application::EXIT_USAGE, $this->runSyscli('domains', 'remove', 'nope.local'));
        self::assertSame([], $this->scripts->calls);
    }

    public function testDomainsList(): void
    {
        self::assertSame(0, $this->runSyscli('domains'));
        self::assertSame("app.local -> 8080\n", $this->terminal->output());
    }

    public function testMenuAsksTheActionAndTheMissingWord(): void
    {
        $this->terminal = new ScriptedTerminal(['10', '6', 'telemetry_off', null]);

        self::assertSame(0, $this->runSyscli());
        self::assertSame([['script' => 'scripts/windows/run.ps1', 'parameters' => ['Action' => 'revert', 'Only' => 'telemetry_off']]], $this->scripts->calls);
    }

    public function testMenuAsksScopeAndSecretOnlyForTheEnvActionsThatUseThem(): void
    {
        $this->terminal = new ScriptedTerminal(['5', '1', '5', '4', '2', 'n', 'CACHE', 'D:\cache', null]);

        self::assertSame(0, $this->runSyscli());
        self::assertFalse($this->terminal->hasUnreadInput());
        self::assertSame(['CACHE' => 'D:\cache'], $this->readJson('config/env.json')['machine']['vars'] ?? null);
        self::assertSame([['script' => 'scripts/env/apply.ps1', 'parameters' => ['Action' => 'apply']]], $this->scripts->calls);
    }

    private function runSyscli(string ...$arguments): int
    {
        return Syscli::application($this->repositoryRoot, $this->scripts, $this->terminal)->run(array_values($arguments));
    }

    private function path(string $relativePath): string
    {
        return $this->repositoryRoot . DIRECTORY_SEPARATOR . $relativePath;
    }

    /** @return array<string, array<string, mixed>> */
    private function readJson(string $relativePath): array
    {
        $decoded = json_decode((string) file_get_contents($this->path($relativePath)), true, 512, JSON_THROW_ON_ERROR);
        self::assertIsArray($decoded);
        /** @var array<string, array<string, mixed>> $decoded */
        return $decoded;
    }

    private function removeDirectory(string $directory): void
    {
        foreach (array_diff(scandir($directory) ?: [], ['.', '..']) as $entry) {
            $path = $directory . DIRECTORY_SEPARATOR . $entry;
            is_dir($path) ? $this->removeDirectory($path) : unlink($path);
        }
        rmdir($directory);
    }
}
