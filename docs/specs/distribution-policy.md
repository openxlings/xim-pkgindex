# Distribution policy

Where binaries are published, whose namespace they carry, and how a change reaches this
repository. [mcpp-index](https://github.com/mcpplibs/mcpp-index) has the same general
rules (`G`) in its own copy of this document, with its own rules (`M`); the rules of this
repository are `X`. CI, review and the skills refer to the rules by number.

## General rules (both indexes)

| # | Rule |
|---|---|
| G1 | A binary — an executable, a shared or static library, an import library — is distributed by xim only. mcpp-index holds source or glue and refers to the xim package. |
| G2 | A change that adds or updates a binary states where it comes from, who produced it, the licence that permits redistributing it, and its sha256. A `url` that names the producer's own release redistributes nothing; a copy on a mirror needs a licence that permits it. |
| G3 | A binding package of mcpp-index does not carry the same (namespace, name) as the xim package it binds: a lookup by name could not tell them apart. |
| G4 | A reference is written in full: `<namespace>:<name>@<version>`. |
| G5 | When a bare name is answered by several packages, the one with no namespace, or `xim`, takes precedence. There is no field for it. The client does not implement this yet, which is one more reason for G4. |
| G6 | A pull request is verified on a pull request in the contributor's fork first, and links it. |
| G7 | What is published carries no local path, user name, e-mail address or token. |

## Namespaces (X1)

A **new package that the community or a third party maintains** sets
`namespace` in `package`, in lower case, and it does not change once published. The
namespace names **who produced the binaries**: an upstream's own release published as it is
takes the upstream's owner (`gale-labs:gale`); a repack or a build of your own takes yours.

A package the **official maintainers** keep — this index, mcpp, mcpplibs, and the
prebuilt libraries this repository's own workflows build (`xim:zlib-dev`) — may leave
`namespace` out; it is then `xim`.

The official owners are listed in [`.github/official-owners.txt`](../../.github/official-owners.txt),
one per line, compared without case with the owner in a package's `repo`. The list only
decides which new recipes CI reminds about. A package whose upstream is not on the list and
whose recipe the official maintainers keep is for the reviewer to accept.

Packages published before this rule keep their names.

## Payloads (X2, X3)

- **X2** A payload keeps the upstream archive's layout (without its wrapper directory) and
  exports its library directories (`exports.runtime.libdirs`), so it can be used at run time
  from xlings and bound by mcpp-index.
- **X3** A recipe is `pkgs/<first letter of its name>/<name>.lua`, with or without a namespace.

Hooks have no limit beyond what [XPackage V2](xpackage-v2.md) and
[Adding a package](../10-adding-a-package.md) already say.

## The pull request (G6)

The fork's `main` is not touched.

```bash
# once: enable Actions on your fork (a fork has them off)
git fetch upstream main
git switch -c <branch> upstream/main                 # change, commit
git push origin upstream/main:refs/heads/ci-base     # the base to compare against, on the fork
git push -u origin <branch>
gh pr create --repo <you>/xim-pkgindex --base ci-base --head <branch>
# when it has passed, the same branch, to the index
gh pr create --repo openxlings/xim-pkgindex --base main --head <you>:<branch>
```

- Passed means `required` succeeded and every other job succeeded or was skipped. A failure
  of infrastructure that the change does not touch is listed, with its link and the reason.
- A later push updates both pull requests; update the link and the head SHA in the
  description. After a rebase, push `ci-base` again.
- Close the fork pull request when the index's one is merged.
- Exempt: the update bot, and maintainers whose branch is in this repository. A change that
  starts no job writes `N/A`.
- A fork has its own caches, so its first run is cold.

The description follows [the template](../../.github/PULL_REQUEST_TEMPLATE.md).
