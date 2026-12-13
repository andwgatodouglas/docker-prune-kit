# docker-prune-kit

Docker leaves dangling images and exited containers behind after every build
and test run. This repo holds a small bash entry point, `bin/docker-prune`,
that counts what would go, asks once, and then prunes.

## Behaviour

- Reads settings from `config/prune.toml`; `--config` points at another file.
- Counts dangling images and stopped containers before touching anything.
- `--dry-run` prints the plan and exits without changing docker state.
- `--yes` skips the prompt; without a TTY the prompt refuses to guess.
- The prompt defaults to no, so an empty answer aborts with exit code 1.
- Unknown config keys are reported on stderr and ignored.
- A missing or unreadable config exits with code 2.

## Config

```toml
[prune]
confirm = true
dangling_images = true
stopped_containers = true
keep_volumes = false
log_level = "info"
```

`keep_volumes = true` adds `docker volume prune --force` to the run. It stays
off by default because volume removal is not recoverable.

## Usage

```console
$ ./bin/docker-prune --dry-run
plan: 2 dangling image(s), 1 stopped container(s)
dry-run: no changes made

$ ./bin/docker-prune --yes
info: removing 2 dangling image(s)
info: removing 1 stopped container(s)
```

## Caveats

- Needs bash 4 or newer and a docker CLI on PATH; no daemon ping is done.
- The parser handles the flat keys above, not the whole TOML grammar.
- Prune calls use `--force`, so docker-wide filters are not applied.

## Tests

```console
$ ./tests/run-tests.sh
12 passed, 0 failed
```
