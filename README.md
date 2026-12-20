# claude-sandbox

Run [Claude Code](https://code.claude.com) on macOS in a container that only sees
the current project folder and can only reach the hosts you allow.

Built on [Colima](https://github.com/abiosoft/colima) and a Squid proxy. You don't
need Docker Desktop or a Docker account.

## Requirements

- macOS (Apple Silicon recommended). Linux and Windows aren't supported.
- [Homebrew](https://brew.sh)
- A Claude Pro or Max subscription.

## Install

```bash
brew install colima docker

git clone https://github.com/YOUR-USERNAME/claude-sandbox.git ~/.claude-sandbox
mkdir -p ~/.local/bin
ln -s ~/.claude-sandbox/claude-sandbox ~/.local/bin/claude-sandbox
```

macOS doesn't put `~/.local/bin` on your `PATH` by default. If `claude-sandbox` isn't
found, add it once and open a new terminal:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

You can clone the repo anywhere; `~/.claude-sandbox` is just a suggestion. Keep it
inside your home folder, because Colima only shares your home folder with its VM
by default.

## Token

Run `claude setup-token` (on your Mac, or any machine with Claude Code). It opens
your browser and prints a one-year token. Keep it in your password manager.

claude-sandbox never writes the token to disk: each run asks for it. To skip the
prompt, set `CLAUDE_CODE_OAUTH_TOKEN` in that shell, for example from your password
manager's CLI.

## Use

```bash
cd ~/code/my-project
claude-sandbox                     # start Claude Code in this folder
claude-sandbox --continue          # resume this project's last session
claude-sandbox --dangerously-skip-permissions
claude-sandbox shell               # bash in a sandbox instead
```

Any arguments are passed through to `claude`. The first run starts Colima and
builds the image, which takes a few minutes. Later runs start in seconds.

Each run creates a fresh internal network and a fresh proxy for that sandbox, and
removes both when it exits. You can run sandboxes for several folders at once, but
only one per folder.

## Allowed hosts

Everything is blocked except the hosts you allow. By default that's only
`api.anthropic.com`, which is all Claude Code needs.

```bash
claude-sandbox hosts                          # list allowed hosts
claude-sandbox allow pypi.org files.pythonhosted.org
claude-sandbox allow https://registry.npmjs.org/some/path   # the host is used
claude-sandbox disallow pypi.org
```

Hosts are matched exactly: allowing `github.com` doesn't allow `api.github.com`.
Changes apply to sandboxes started afterwards. When a sandbox exits, it lists the
hosts it was refused, so you can see what to allow.

The list is kept in `squid/.allowed_hosts` in the clone. It's git-ignored, so
updates never overwrite it.

## Updating

```bash
cd ~/.claude-sandbox && git pull   # update claude-sandbox itself
claude-sandbox rebuild             # update Claude Code inside the image
```

Claude Code's auto-update is off inside the container, so run `claude-sandbox rebuild`
when you want a new version. To add toolchains your projects need (Python, Go,
...), edit the `Dockerfile`. The next `claude-sandbox` run rebuilds the image
automatically.

## What's isolated

- Only the project folder is mounted, at the same path as on your Mac. The
  claude-sandbox clone itself, folders inside it and folders containing it are
  refused, so code inside can't change the script, `squid.conf` or the allowlist.
- The project's `.git` is mounted read-only, so code inside can't plant git hooks
  or config that would run on your Mac. Claude can read history and diffs but
  can't commit; commit from your Mac. A `.git` that is a symlink is refused,
  since mounting it would expose the folder it points to.
- Each sandbox has its own internal Docker network and its own proxy, which is its
  only route out. Sandboxes can't reach each other.
- Each project folder has its own Docker volume for Claude Code's settings and
  history (`claude-sandbox-<folder>-<hash>-config`), so nothing written from one
  project's sandbox reaches another's.
- Claude runs as a non-root user with all Linux capabilities dropped.

**Limitations:**

- Anything in the container can read your token. The allowlist limits where the
  token could be sent, but `api.anthropic.com` is on it.
- Everything else in the project folder is writable, and some of it runs on your
  Mac when you use it: nested repos' `.git` folders (only the top-level one is
  read-only), a `.git` created inside the sandbox, `package.json` scripts,
  `Makefile`s, editor task files. Review changes before running them.
- Squid filters by hostname. It doesn't inspect what is sent to allowed hosts.
- DNS isn't filtered by the proxy. This assumes a recent Docker engine (26 or
  newer, which Colima ships), where containers on an internal network can't look
  up outside names. Older engines forward those lookups, which code in the
  sandbox could use to leak data in hostnames (`<data>.attacker.example`). Check
  with `docker version` if you're unsure.
- One sandbox per folder is enforced on a best-effort basis only. Two runs
  started in the same folder at the same moment can both start and remove each
  other's containers, killing a session. This doesn't widen network access.

## Troubleshooting

- **Network calls fail:** exit the sandbox; it lists the hosts it refused. Allow
  the ones you need with `claude-sandbox allow` and start it again.
- **"the proxy didn't start":** its log is printed above the message.
- **"a sandbox is already running for this folder":** only one sandbox per folder
  can run at a time. If none is running (say, after the Mac crashed), run the
  `docker` command the message shows to clear what's left.
- **"refusing to share ... it overlaps claude-sandbox itself":** you ran it from
  the clone, a folder inside it, or a folder above it. Run it from the project
  folder, or move the clone (e.g. to `~/.claude-sandbox`).
- **"refusing to start: ... .git is a symlink":** a real checkout never has one,
  so code in an earlier sandbox may have created it. Check where it points with
  the `ls -l` command the message shows, then remove it (`rm .git` removes only
  the link).
- **You also have Docker Desktop or OrbStack:** that's fine. claude-sandbox always
  uses Colima's engine (`DOCKER_CONTEXT=colima`), whatever your current Docker
  context is.
- **The project folder is empty inside the container:** the folder is outside your
  home folder. Move it under `~`, or add a mount in `~/.colima/default/colima.yaml`.

## Uninstall

```bash
docker ps -aq --filter label=claude-sandbox | xargs docker rm -f
docker network ls -q --filter label=claude-sandbox | xargs docker network rm
docker volume ls -q --filter label=claude-sandbox | xargs docker volume rm
docker rmi claude-sandbox
rm ~/.local/bin/claude-sandbox
rm -rf ~/.claude-sandbox
```
