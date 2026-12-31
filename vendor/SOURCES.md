# Vendored Upstream Sources

Both upstream repositories are vendored directly as tracked files (nested `.git` directories removed) so internal/offline clones work immediately without submodules or external GitHub access.

| Directory | Upstream URL | Pinned Commit | Vendored On |
| --- | --- | --- | --- |
| `vendor/mattpocock-skills` | `https://github.com/mattpocock/skills` | `558baad362af1352fb24c7998d758ba15ed8d581` | 2026-12-31 |
| `vendor/pstack` | `https://github.com/backnotprop/pstack` | `dc8edf6e5e0dcff3bfd5ab6e4390916df0ad0c44` | 2026-12-31 |

## Refreshing

```bash
rm -rf vendor/mattpocock-skills vendor/pstack
git clone --depth 1 https://github.com/mattpocock/skills vendor/mattpocock-skills
git clone --depth 1 https://github.com/backnotprop/pstack vendor/pstack
git -C vendor/mattpocock-skills rev-parse HEAD
git -C vendor/pstack rev-parse HEAD
rm -rf vendor/mattpocock-skills/.git vendor/pstack/.git
# Update commit SHAs above, then commit and push.
```
