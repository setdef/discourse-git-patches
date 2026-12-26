# discourse-git-patches

A [Discourse](https://www.discourse.org/) plugin for forums that take patches by email. People send their commits with [`git send-email`](https://git-scm.com/docs/git-send-email), read each other's diffs in a topic, and apply them with [`git am`](https://git-scm.com/docs/git-am).

[![CI](https://github.com/setdef/discourse-git-patches/actions/workflows/ci.yml/badge.svg?branch=trunk)](https://github.com/setdef/discourse-git-patches/actions/workflows/ci.yml?query=branch%3Atrunk)

Discourse can turn an email into a topic, but it trims what it takes for signatures and quotations, and that takes the diff out of a patch. Its setting `trim incoming emails` can turn that off, but for every email on the forum, and the diff is then Markdown, in text that people can edit. With this plugin, a patch arrives whole, and other email is trimmed as before:

- **Readers see the whole commit:** its message, its author's name, and its diff in a code block with syntax highlighting.
- **Maintainers apply it with one command**, shown under the diff. It makes a commit with the author, message, and changes that arrived.
- **Editing a post never changes its patch**, because Discourse keeps the patch apart from the post's text.
- **Only people who can see a post can open its patch**, and nobody can open it once the post is deleted.

Use it if you run a self-hosted Discourse forum for a project that takes patches by email, or that will. The people who send patches need no plugin, no browser, and, if you allow it, no account on your forum.

## From an email to a commit

Ada runs `git send-email` on her latest commit:

```sh
git send-email --to=patches@forum.example.com -1
```

A few moments later, the forum has a topic titled "[PATCH] Greet by name". Its post has the commit message, and under that the author, the diff, and the command that applies it:

````markdown
```text
Greet by name

A greeting reads warmer with the reader's name in it.

Signed-off-by: Ada Example <ada@example.com>
```

Author: Ada Example

```diff
 greeting.rb | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/greeting.rb b/greeting.rb
index 4019277..3a2b886 100644
--- a/greeting.rb
+++ b/greeting.rb
@@ -1,3 +1,3 @@
-def greeting
-  "Hello"
+def greeting(name)
+  "Hello, #{name}"
 end
-- 
2.54.0
```

Patch file: `curl -fsSL https://forum.example.com/git-patches/42.patch | git am`
````

Cy runs that command in a clone of the project, and looks at the commit it makes:

```console
$ curl -fsSL https://forum.example.com/git-patches/42.patch | git am
Applying: Greet by name
```

The commit in Cy's clone has Ada Example as its author and Cy as its committer.

## Compatibility

| You need | Version |
| - | - |
| A self-hosted Discourse forum | 2027.1.0-latest or later |
| Incoming email on that forum | [Direct delivery](https://meta.discourse.org/t/configure-direct-delivery-incoming-email-for-self-hosted-sites/49487) or [POP3 polling](https://meta.discourse.org/t/set-up-reply-by-email-with-pop3-polling/14003) |
| Git on the forum's server | 2.47 or later. Discourse's Docker image has 2.47.3. |
| Git, for people who apply patches | 2.39.2 or later, which refuses patches that write in `.git` or beyond a symbolic link |
| `curl`, for the command under each diff | Any |

If your forum stays on Discourse 2026.12.0-latest, install v0.2.1 of the plugin, not the newest.

The plugin finds a patch in the plain text of an email, as `git send-email` sends it, and not in attachments. [What a patch's post shows](docs/reference/patch-posts.md#known-limits) lists its other limits.

## Installation

Back up your forum before you install any plugin.

1. On your server, open `/var/discourse/containers/app.yml`, which has your forum's configuration. Add the plugin's `git clone` line to the commands under `after_code`, beside those of any plugins you have:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone --branch v0.3.0 https://github.com/setdef/discourse-git-patches.git
   ```

   Use the newest version in the [list of tags](https://github.com/setdef/discourse-git-patches/tags).

2. Rebuild the forum. Visitors can't reach it while it rebuilds.

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

Discourse's guide to [installing plugins](https://meta.discourse.org/t/install-plugins-on-a-self-hosted-site/19157) has more about `app.yml`.

The plugin is on as soon as the forum is rebuilt.

## Getting started

1. **Set up incoming email**, if your forum doesn't have it, with Discourse's guide to [direct delivery](https://meta.discourse.org/t/configure-direct-delivery-incoming-email-for-self-hosted-sites/49487) or to [POP3 polling](https://meta.discourse.org/t/set-up-reply-by-email-with-pop3-polling/14003).
2. **Let email start topics and reply to them.** In the admin site settings, turn on `email in` and `reply by email enabled`. Without the second, Discourse refuses every patch of a series after its first email, because Git sends the others as replies to it.
3. **Give a category an address.** In the category's settings, put an address that reaches your forum, such as `patches@forum.example.com`, in "Custom incoming email address". To take patches from people with no account, turn on "Accept emails from anonymous users with no accounts".
4. **Let your members send patches.** Add the groups whose members may send them to the site setting `email in allowed groups`. By default, Discourse refuses patches from members below trust level 2, even where it takes them from people with no account.
5. **Check who sends your forum's email.** Anyone can write a member's address in the From line of an email. [Check who sends your forum's email](docs/check-senders.md) explains how to have forged email stopped, and what that doesn't stop.
6. **Send yourself a patch**, from any repository:

   ```sh
   git send-email --to=patches@forum.example.com -1
   ```

   If no topic appears, look for the email in the admin pages under "Email logs": the "Rejected" log has the reason that Discourse refused it. If a topic appears with no diff, [find out why](docs/reference/messages.md#reasons-that-a-patch-isnt-offered).

Then tell people where to send patches, and link them to [Send a patch](docs/how-to/send-a-patch.md). [Set up a category for patches](docs/how-to/accept-patches.md) has the other choices, such as whether a series of patches is one topic.

## Settings

Both settings are in the admin site settings, and both are on until you turn them off.

| Setting | While it is on | While it is off |
| - | - | - |
| `git patches enabled` | The plugin posts patches, shows them, and serves their files. | The plugin does nothing. Discourse trims patches like any other email, shows no diffs, and serves no patch files. Patches already saved come back when you turn it on again. |
| `git patches serve files` | Anyone who can see a post can open its patch file, which has the author's name and email address. The command is under the diff. | Diffs are still shown, with no link or command, and nobody can open a patch file. |

A change to either one takes a while to reach every post on a forum with many patches, because Discourse redraws those posts in the background.

## Documentation

The [documentation site](https://dgpatches.setdef.com/docs/) has the pages of the newest release.

For people who send, read, or apply patches:

- [Send a patch](docs/how-to/send-a-patch.md): set up `git send-email`, and send a patch, a new version, or a series.
- [Apply a patch](docs/how-to/apply-a-patch.md): the command under the diff, what to check in the commit it makes, and what to do when it fails.
- [What a patch's post shows](docs/reference/patch-posts.md): which emails become patches, what each part of the post is, and the plugin's known limits.
- [When a patch isn't offered](docs/reference/messages.md#reasons-that-a-patch-isnt-offered): each reason that a post can give, and how to fix it.

For admins:

- [Set up a category for patches](docs/how-to/accept-patches.md): who may send patches, how series are posted, and review before posting.
- [Check who sends your forum's email](docs/check-senders.md): stop forged email, and answer the two warnings on your dashboard.
- [Save the patches of earlier posts](docs/how-to/save-earlier-patches.md): the `git_patches:save` task, for email that arrived before the plugin. Read it before you run the task, because you can't undo it.
- [Take a patch down](docs/how-to/take-down-a-patch.md): remove a patch or its author's address, and what happens when you anonymize an account.
- [Upgrade](docs/how-to/upgrade.md): how to upgrade, and what happens by itself after an upgrade from v0.1.0 or v0.1.1.

The [changelog](CHANGELOG.md) lists what changed in each version, and the [latest release](https://github.com/setdef/discourse-git-patches/releases/latest) has its notes. [docs/contributors/](docs/contributors/) is for people who change the plugin.

## Questions and problems

Ask in the [forum's category](https://forum.setdef.com/c/discourse-git-patches), or email [replies+discourse-git-patches@forum.setdef.com](mailto:replies+discourse-git-patches@forum.setdef.com). For a problem, say which versions of the plugin and of Discourse you run, and what the post shows. Remove names and addresses from any email you include.

GitHub issues are for maintainers.

Report a vulnerability in private, as [SECURITY.md](SECURITY.md) says.

## Contributing

Send patches to [replies+discourse-git-patches@forum.setdef.com](mailto:replies+discourse-git-patches@forum.setdef.com) with `git send-email`. The project takes no pull requests. [CONTRIBUTING.md](CONTRIBUTING.md) has the rules for changes.

## License

discourse-git-patches is under the [MIT License](LICENSE).

## How this was made

I use three words for how code and prose comes to exist. Code or prose I wrote, I typed by hand, with nothing generated. Code or prose I wrought, an AI agent generated while I iterated with it, and I reviewed every change before committing it, so I take responsibility for every diff. Code or prose I requested, an agent built with little or no review from me, in the style of a "dark factory."

All of discourse-git-patches (its code, tests, and documentation, this README included) is requested. Agents built it from my goals and decisions, with little review of the diffs. In place of review, the project's rules require test-driven development with each new test seen to fail first, 100% test coverage of each file, and every change to pass the specs, RuboCop, and Syntax Tree with no errors or warnings. [declare-ai.org](https://declare-ai.org/1.0.0/total.html)
