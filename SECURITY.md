# Security policy

## Report a vulnerability

Report it in private, with [GitHub's private vulnerability reporting](https://github.com/setdef/discourse-git-patches/security/advisories/new). Don't report it in a forum topic, an email to the forum, or a GitHub issue, because anyone can read those.

Say:

- what someone could do with it, and what they need first, such as an account on the forum
- the steps that show it, with an email that does, if an email causes it
- the versions of the plugin and of Discourse
- the version of Git, if it is about applying a patch file

Put invented names and addresses in any email you include.

A fault in how the plugin reads an email, keeps a patch, shows it, or serves its file is a vulnerability in this plugin. Examples are a patch file that someone can open without being able to see its post, a patch file that `git am` makes a different commit of than of the email it came in, and a script in an email that a reader's browser runs.

## Supported versions

Fixes ship in a new release. Run the [latest release](https://github.com/setdef/discourse-git-patches/releases/latest) to have them.

From 1.0.0 on, an older minor version gets fixes too, in a patch release such as 1.0.1 once 1.1.0 is out:

- **A security fix** goes to the newest older minor version of each of the two newest major versions that have one. With 2.1.0 as the latest release, those are 2.0 and the newest 1.x.
- **Any other fix** goes to the newest older minor version alone, which is 2.0 in that example.

Other older versions don't get fixes, and neither does any 0.x version. [How to upgrade the plugin](docs/how-to/upgrade.md) moves a forum to a version that does.

## Risks that stay with you

- **Who sent an email.** The plugin doesn't check senders. [Check who sends your forum's email](docs/check-senders.md) explains how to have Discourse or your mail server do it.
- **Who wrote a patch.** An email can credit any author, and nobody checks that name. The same is true of every patch that `git am` reads.
- **What a patch does.** Read the commit that `git am` makes before you build it, run it, or push it. [Apply a patch](docs/how-to/apply-a-patch.md) has what to look for.
