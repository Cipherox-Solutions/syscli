# installer

Sets up a new Windows machine from this repository. Run `installer\setup.bat`; `setup.bat -Yes` takes every default.

`setup.bat` starts `setup-source.ps1`, which asks for administrator rights and then:

1. sets up syscli itself: PHP, Composer, `composer install --no-dev` and PATH
2. installs the packages in `config/packages.json`, WSL, your git identity and an SSH key
3. shows the plan for folder links, tools, app settings, environment variables and Windows settings, and applies each one you confirm

Re-running is safe: what is already in place is skipped, and failures are listed at the end. The full walk-through is [docs/installer.md](../docs/installer.md).
