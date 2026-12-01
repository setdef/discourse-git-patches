# discourse-git-patches

[![Discourse Plugin](https://github.com/setdef/discourse-git-patches/actions/workflows/discourse-plugin.yml/badge.svg?branch=trunk)](https://github.com/setdef/discourse-git-patches/actions/workflows/discourse-plugin.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A [Discourse](https://www.discourse.org/) plugin for forums that take patches by email, the way a mailing list does. When someone sends a patch to a category's address with [`git send-email`](https://git-scm.com/docs/git-send-email), the plugin posts the email whole, with the diff in a code block, and puts a download link and a [`git am`](https://git-scm.com/docs/git-am) command under the post.

It's for the admin of a self-hosted Discourse forum whose project reviews patches by email, and for the people on that forum who read and apply them. Without the plugin, Discourse trims every incoming email to drop quoted replies and signatures, and it cuts a patch email at the `---` line above the diffstat, so the post has the commit message and not the diff. If you turn off Discourse's `trim incoming emails` setting, Discourse stops trimming every email on the site, and posts the diff as Markdown, which can [change a patch until it no longer applies](https://discourse.nixos.org/t/discourse-patch-submission-is-not-fit-for-purpose/4757). The plugin leaves every other email trimmed, and puts the diff in a fenced code block that no line of the patch can close.

## A patch on the forum

`git format-patch` writes this email, and Ada sends it to the category's incoming address:

```text
From: Ada Example <ada@example.com>
Date: Tue, 3 Nov 2026 10:00:00 +0000
Subject: [PATCH] Greet by name
To: patches@example.com

A greeting reads warmer with the reader's name in it.

Signed-off-by: Ada Example <ada@example.com>
---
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

Discourse makes a topic titled "[PATCH] Greet by name", and the plugin gives its first post this Markdown: the commit message in a `text` code block, a line naming the author, and everything after the `---` line in a `diff` code block.

````markdown
```text
Greet by name

A greeting reads warmer with the reader's name in it.

Signed-off-by: Ada Example <ada@example.com>
```

<p>Author: Ada Example</p>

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
````

Readers see the commit message and the author's name as they are in the patch, character for character, with the message's line breaks and indentation. Discourse makes no formatting, link, image, onebox, emoji, hashtag, or mention of either, so a `Cc: @name` line in a commit message notifies nobody.

Under the post, the plugin adds a link to the patch file and the command that applies it. For post 1234 on `forum.example.com`, the note reads:

> [Download this patch](https://forum.example.com/git-patches/1234.patch): `curl -fsSL https://forum.example.com/git-patches/1234.patch | git am`

A reader who runs that command in their clone gets the commit Ada made, with her name, address, date, and message.

## Compatibility

| | |
| - | - |
| Discourse | 2026.12.0-latest, at commit [`8b6d783`](https://github.com/discourse/discourse/commit/8b6d783806466e3ebdaa1aadd7e1bcb1795b1bee) |
| Hosting | A self-hosted Discourse from the [standard install](https://meta.discourse.org/t/install-plugins-on-a-self-hosted-site/19157), whose `containers/app.yml` you can edit |
| Emails | Patches inline in a plain-text part, as `git send-email` sends them |
| Applying | `git`, and `curl` for the one-line command |

To post a patch untrimmed, the plugin overrides `select_body`, a private method of Discourse's email receiver. If a Discourse release renames or changes that method, Discourse trims new patch emails like any other email. Their downloads still work, because the plugin builds each download from the email Discourse keeps with the post.

## Installation

1. Set up incoming email, if your forum doesn't receive email yet: Discourse's guides cover [direct delivery](https://meta.discourse.org/t/configure-direct-delivery-incoming-email-for-self-hosted-sites/49487) and [POP3 polling](https://meta.discourse.org/t/set-up-reply-by-email-with-pop3-polling/14003). Turn on the `email in` setting, and give each category that takes patches an incoming email address. Discourse takes email from people with no account on the forum only in a category set to accept it.
2. In `containers/app.yml`, clone a tag of the plugin into `plugins/` in the `after_code` hook, after the line for `docker_manager`, as Discourse's guide to [installing plugins](https://meta.discourse.org/t/install-plugins-on-a-self-hosted-site/19157) shows:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/discourse/docker_manager.git
             - git clone --depth 1 --branch v0.1.1 https://github.com/setdef/discourse-git-patches.git
   ```

   `git clone` checks out the release whose tag follows `--branch`. To upgrade, put the newest tag from the [tags page](https://github.com/setdef/discourse-git-patches/tags) there and rebuild.
3. Rebuild the container:

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

The plugin is on once the rebuild finishes, with both of its settings on.

## Settings

Both are site settings. Search for `git_patches` in the admin's site settings to find them.

| Setting | Default | When on | When off |
| - | - | - | - |
| `git_patches_enabled` | `true` | The plugin posts each patch email whole. | The plugin does nothing. Discourse trims patch emails like any other, and the forum answers 404 to every download. |
| `git_patches_public_download` | `true` | Anyone who can see a patch's post can download its patch file, and the post shows the link and the `git am` command. | The forum answers 404 to every download at once. Discourse drops the link from a post when it next rebakes the post. |

## Using it

**Sending a patch.** Contributors send patches to the category's address, as they would to a mailing list:

```sh
git send-email --to=patches@forum.example.com -1
```

The plugin treats an email as a patch when its plain-text part has the form `git format-patch` writes: a `---` line, a diffstat after it, and at least one `diff --git` line after that. The subject doesn't matter. This holds for every email Discourse turns into a post, whether a new topic or a reply.

The plugin takes the author's name from the patch's in-body `From:` line, which `git send-email` adds when the author isn't the sender, and otherwise from the email's `From:` header. The post shows the name only, never the address. Discourse makes the post under the sender's account, and the sender may not be the author.

**Applying a patch.** In your clone, run the command under the post. Or download the file from the link, and apply it:

```sh
git am 1234.patch
```

**Series.** Each email of a series becomes a separate post, with a separate download, so apply a series one patch at a time, in order. A patch sent as a reply, such as `[PATCH 2/3]` answering its series' cover letter, becomes a reply in the cover letter's topic, in the same form. Discourse threads a reply by its `In-Reply-To` header when the category is a mailing list mirror, or when the `find related post with key` setting is off and `reply by email enabled` is on.

**Everything else.** A cover letter (`[PATCH 0/3]`, which has a diffstat but no diff), a review, or any other email that isn't a patch gets Discourse's trimming as before.

## What the download publishes

The patch file at `/git-patches/POST_ID.patch` contains what `git am` needs: a `From:` line with the author's name and email address as they are in the patch, `Date:`, `Subject:`, the commit message, a `---` line, and the diff. The plugin serves the file to everyone who can see the post, signed in or not, so it publishes the author's address, as a mailing list archive does; in a public category, that is everyone. The file has no other header of the email: no `Received:`, `Message-ID`, or `To:`. Addresses in the commit message, such as a `Signed-off-by:` line, are in the file as they are in the post.

The plugin builds the file from the email Discourse keeps with the post, each time someone downloads it, so editing the post doesn't change the patch. To stop publishing addresses, turn off `git_patches_public_download`.

## Known limits

- The plugin reads only a patch inline in the email's plain-text part. A patch without a diffstat (`git format-patch --no-stat`), a patch attached as a file, a diff pasted into an email by hand, and an email with no plain-text part all get Discourse's trimming, like any other email.
- The commit message is in a code block, in a fixed-width font. A line of it wider than the post doesn't wrap: you scroll the block horizontally to read the rest.
- From a sender with an account, Discourse refuses a patch whose post would be longer than the site's `max post length` (32,000 characters by default), as it refuses any email that long. Discourse doesn't check the length of posts from staged users, the accounts it makes for senders it doesn't know.
- The plugin doesn't check what a patch changes, so read a patch before you apply it. Git refuses a patch that writes inside `.git` or beyond a symbolic link in version 2.39.2 and later, and in 2.30.8, 2.31.7, 2.32.6, 2.33.7, 2.34.7, 2.35.7, 2.36.5, 2.37.6, and 2.38.4. Older versions of Git miss some of these cases.
- `curl` fetches the patch as a visitor who isn't signed in, so the command under a post in a category that only some people can see gets a 404. Members download the file from the link while signed in, then run `git am` on it.
- Each download is one patch. There's no download of a whole series.

## Questions, problems, and patches

Ask and report in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches) of the setdef forum, or email `replies+discourse-git-patches@forum.setdef.com`. For a problem, give the Discourse version, the plugin's version (its tag), and, if you can, the patch email with its addresses replaced. Report a security problem privately, as [SECURITY.md](SECURITY.md) says, never in the category.

Send a patch with [`git send-email`](https://git-send-email.io) to the same address. This plugin posts it whole, with a link to download it for `git am`. The repository's GitHub issues are for the maintainers, and the project takes patches by email, not as pull requests.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) has the rules for changing the plugin: how to run its specs and checks, how to write commits, and which changes to ask the maintainer about first.

## License

MIT; see [LICENSE](LICENSE). You may use, change, and redistribute the plugin, on any forum, as long as you keep the copyright and license notice in copies.

## How this was made

I use four words for how code and prose comes to exist. Code or prose I wrote, I typed by hand, with nothing generated. Code or prose I wrought, an AI agent generated while I iterated with it, and I reviewed every change before committing it, so I own every diff. Code or prose I requested, an agent built with little or no review from me, but I take ownership of the outcome or product because I tested and iterated. Code or prose I rushed, an agent built with little or no feedback from me, and may or may not be useful (or safe).

All of discourse-git-patches (its code, tests, and documentation, this README included) is rushed: an agent built it from my goals and decisions. In place of review, its specs run inside Discourse before each push and in CI after it. [declare-ai.org](https://declare-ai.org/1.0.0/total.html)
