# Local domains

Reach a container at `http://myapp.local` instead of `http://localhost:3343`.

## How it works

The hosts file maps a name to an IP and knows nothing about ports. So two things work together:

1. **Hosts file:** sends `myapp.local` to `127.0.0.1`.
2. **Proxy on port 80:** Caddy in Docker reads which name was requested and forwards it to the right place.

Both are generated from `config/domains.json`.

## Adding a domain

To a port the container publishes:

```bash
syscli domains add myapp.local 3343
```

To a container by name, with no published port. The container must be on the `devnet` network:

```bash
syscli domains add myapp.local my_container:80
```

To see what's running and on which ports:

```bash
syscli domains containers
```

To put a container on `devnet`, add this to its compose file:

```yaml
services:
  app:
    networks: [default, devnet]
networks:
  devnet:
    external: true
```

## The config file

```json
{
  "domains": {
    "myapp.local": 3343,
    "other.local": "my_container:80"
  }
}
```

After editing by hand, run:

```bash
syscli domains apply
```

## What apply does

1. Checks every domain and target.
2. Rewrites only the block between `# cx_syscli domains start` and `# cx_syscli domains end` in the hosts file. **Lines outside it are never touched.** UAC appears only if the block changes.
3. Generates `.local/domains/Caddyfile`.
4. Creates the `devnet` network if missing.
5. Starts the proxy, and restarts it if the config changed.

The proxy has `restart: unless-stopped`, a 64 MB limit (it uses about 13 MB), and comes back with Docker.

## Rules

- **One thing can hold port 80.** A project publishing `80:80` conflicts with the proxy. Change that project to a high port, such as `8081:80`, and add a domain for it.
- **A name already on 127.0.0.1 in another hosts line** gets no second entry. A name pointing anywhere else is refused until you remove that line.
- **HTTP only.** There's no local HTTPS. Websockets pass through.
- **Apps see the domain you used.** The original `Host` is forwarded. Apps that store their own URL, such as WordPress, must have it set to match, or they redirect you back.
- **`.local` can be slow.** It's reserved for network discovery on some systems. If a name resolves slowly, use `.localhost` or `.test`.
- **A name with no route** returns an empty 200, not an error. If a page comes up blank, check the spelling.

## Files

| File | Purpose |
|---|---|
| `config/domains.json` | your domains |
| `scripts/domains/apply.ps1` | the logic |
| `scripts/domains/docker-compose.yml` | the proxy container |
| `.local/domains/Caddyfile` | generated; don't edit it |
