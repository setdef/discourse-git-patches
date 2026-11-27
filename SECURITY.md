# Security policy

## Report a vulnerability privately

Report a vulnerability in discourse-git-patches through GitHub's private vulnerability reporting, never in its [forum category](https://forum.setdef.com/c/discourse-git-patches), in an email thread, or anywhere else others can read it:

1. Open [the repository's Security tab](https://github.com/setdef/discourse-git-patches/security) and choose **Report a vulnerability**, or go straight to [a new private advisory](https://github.com/setdef/discourse-git-patches/security/advisories/new).
2. Fill in the form. Only the project's maintainers can see what you send.

If you aren't sure that a problem is a vulnerability, report it privately anyway.

## What to include

- The plugin's version: the release tag you cloned, or the commit if you cloned a branch.
- Your Discourse version, from `/admin` on your forum.
- How to reproduce the problem: the plugin's settings, the patch email you sent, and what happened.

## Which versions get fixes

[The README's Compatibility section](README.md#compatibility) names the Discourse version the plugin works with. It makes no promise that an earlier release gets a fix. A fix ships in a new release, so install [the latest release](https://github.com/setdef/discourse-git-patches/releases/latest).
