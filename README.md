# ship-kit

Shared GitHub workflows for small apps. Each piece is separate and off until an app adds it, so you turn them on one at a time.

- **Ship gate**: deploy up to 3 times a day.
- **Health check**: fail the deploy if a container is not healthy.

A merge does not deploy. Three times a day, the gate counts the commits that wait. If one or more wait, the app's checks run, then its deploy. Small PRs stay small, and an app deploys 3 times a day at most.

## At a glance

```
merge ─► main   (no deploy)

06 / 12 / 18 UTC, or by hand:
 gate: commits since `live` tag?
   0  ─► stop (costs nothing)
   1+ ─► app checks
           ─► app deploy
                ─► mark-live: move `live`
```

```
before            after
merge→deploy ×N   merge ×N
agent counts      gate ×3/day
"batch your PRs"  PRs stay small
```

## Use it in an app

1. Copy [`examples/ship.yml`](examples/ship.yml) to `.github/workflows/ship.yml` in the app.
2. In the app's checks workflow, add `workflow_call:` under `on:`.
3. In the app's deploy workflow, add `workflow_call:` under `on:`. Remove its `push:` trigger.
4. Let the app's repo use ship-kit. If its Actions setting allows only selected actions, add this pattern: `k-flynn-webdev/ship-kit/*`.
5. Run **ship** by hand once (Actions tab, or `gh workflow run ship.yml`). There is no `live` tag yet, so it ships and makes the tag.

## The workflows

**`gate.yml`**: decides if the app ships now. It ships only the default branch.

- `force`: ship when nothing waits. Default `false`.
- `min-commits`: how many commits must wait. Default `1`. Raise it to batch deploys.
- `tag`: the tag that marks the live commit. Default `live`.
- `runs-on`: runner labels as JSON. Default `"ubuntu-latest"`. A self-hosted runner, for example `["vps-prod-01-contabo"]`, uses no Actions minutes.
- Outputs: `ship` (`"true"` or `"false"`) and `waiting` (a number, empty before the first ship).

**`mark-live.yml`**: moves the `live` tag to the commit that was shipped. Run it after the deploy passes. Give its job `contents: write`.

- `tag` and `runs-on`: the same as the gate.

## See what is live

```sh
git fetch --tags --force
git log --oneline live..main   # waiting to ship
```

## Health check

```
deploy ─► wait 120s ─► each container:
          running, healthy, 0 restarts?
            yes ─► mark-live moves `live`
            no  ─► red run, `live` stays
```

Add it as the last step of the app's deploy job. It must run on the server that runs the containers. It does not need the ship gate.

```yaml
- uses: k-flynn-webdev/ship-kit/health-check@v1
  with:
      containers: my-api my-web
```

- `containers`: container names, separated by spaces. Each one needs a healthcheck.
- `wait-seconds`: how long to wait before the check. Default `120`.

It does not roll back. With the ship gate, `live` does not move, so the next timed run deploys the same commits again.

The restart count must be 0, so use it after a deploy that makes new containers (`docker compose up -d --force-recreate`).

## Versions

Apps use `@v1`. A change that does not break callers moves the `v1` tag. A change that breaks callers gets `v2`.

## Tests

- `lint.yml` runs actionlint on each PR.
- `test-health-check.yml` runs the health check against real containers on each PR that changes it.
- `self-test.yml` runs the full chain on ship-kit itself, with a fake deploy and the tag `selftest-live`. Run 1 has no tag, so it must ship. Run 2 finds 0 commits waiting, so it must stop.
