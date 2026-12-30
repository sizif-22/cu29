# The terminal's shell

`install.py --zsh` copies `zshrc` to `~/.zshrc`. Your own additions go in `~/.zshrc.local`. `theme.zsh` draws the prompt, without a framework: about 1 MB more than plain bash.

| sign | meaning |
|---|---|
| `↑2` `↓1` | commits to push, commits to pull |
| `+3` `~2` `?1` | files ready to commit, changed, new |
| `!1` `≡1` | files in conflict, things put aside with `git stash` |
| `✓` | nothing changed |
| `✗ 1` | the last command failed, with its code |

Git is asked in the background, because it can need many seconds on a slow disk. The colours are in `cu` at the top.
