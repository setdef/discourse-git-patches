# discourse-git-patches

[![Discourse Plugin](https://github.com/setdef/discourse-git-patches/actions/workflows/discourse-plugin.yml/badge.svg?branch=trunk)](https://github.com/setdef/discourse-git-patches/actions/workflows/discourse-plugin.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A [Discourse](https://www.discourse.org/) plugin for forums that take patches by email, as a mailing list does. When someone sends a patch with [`git send-email`](https://git-scm.com/docs/git-send-email), the plugin posts it whole: the commit message, the author's name, and the diff in a code block. Anyone who can see the post can download the patch and apply it with [`git am`](https://git-scm.com/docs/git-am).

Without the plugin, Discourse trims every incoming email to drop quoted replies and signatures. It cuts a `git format-patch` email at the `---` line above the diffstat, so the post keeps the commit message and loses the diff. Turning off Discourse's `trim incoming emails` setting keeps the diff, but for every email on the site, and as Markdown, which can [change a patch until it no longer applies](https://discourse.nixos.org/t/discourse-patch-submission-is-not-fit-for-purpose/4757). The plugin leaves every other email trimmed as before, and puts the diff in a fenced code block that no line of the patch can close.

## What a patch becomes

Ada Example sends this email to a category's incoming address:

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

Discourse makes a topic titled "[PATCH] Greet by name", and the plugin gives its first post this Markdown:

````markdown
Greet by name

A greeting reads warmer with the reader's name in it.

Signed-off-by: Ada Example <ada@example.com>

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
````

Under the post, the plugin adds a link to the patch file and the command that applies it, such as:

```sh
curl -sL https://forum.example.com/git-patches/1234.patch | git am
```

A patch sent as a reply, such as `[PATCH 2/3]` answering its series' cover letter, becomes a reply in the cover letter's topic, in the same form. Discourse threads a reply by its `In-Reply-To` header when the category is a mailing list mirror, or when the `find related post with key` setting is off and `reply by email enabled` is on.

## Which emails are patches

The plugin treats an email as a patch when its plain-text part has the form `git format-patch` writes: a `---` line, a diffstat after it, and at least one `diff --git` line after that. The subject doesn't matter. This covers every email Discourse turns into a post, whether a new topic or a reply.

Everything else, a cover letter (`[PATCH 0/3]`, which has a diffstat but no diff) and an ordinary reply included, gets Discourse's trimming as before.

The plugin takes the author's name from the patch's in-body `From:` line, which `git send-email` adds when the author isn't the sender, and otherwise from the email's `From:` header. The post shows the name only, never the address.

## Compatibility

| | |
| - | - |
| Discourse | 2026.11.0-latest, at commit [`727f756`](https://github.com/discourse/discourse/commit/727f7566295ea82e955371ea1a45af9c77115df0) |
| Emails | A plain-text part, as `git send-email` sends |

To post a patch untrimmed, the plugin overrides a private method of Discourse's email receiver, which has no plugin API for this. If a Discourse release renames that method, the plugin stops recognizing patches, and Discourse trims patch emails like any other email.

## Installation

In your Discourse container's `app.yml`, clone a tag of the plugin into `plugins/` in the `after_code` hook. Pick the newest tag from the [tags page](https://github.com/setdef/discourse-git-patches/tags) and put it after `--branch`:

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone --depth 1 --branch TAG https://github.com/setdef/discourse-git-patches.git
```

Then rebuild the container:

```sh
cd /var/discourse
./launcher rebuild app
```

The plugin works on emails Discourse already receives, so set up incoming email first: turn on the `email in` setting, and give each category that takes patches an incoming email address.

## Settings

Both are site settings, which an admin changes in Discourse's admin settings.

| Setting | Default | Meaning |
| - | - | - |
| `git_patches_enabled` | true | When on, the plugin posts each patch email whole. When off, the plugin does nothing, and Discourse trims patch emails like any other. |
| `git_patches_public_download` | true | When on, anyone who can see a patch's post can download its patch file, and the post shows the link and the `git am` command. When off, the plugin answers 404 to every download at once, and Discourse drops the link from a post when it next rebakes the post. |

## What the download publishes

The patch file at `/git-patches/POST_ID.patch` contains what `git am` needs: a `From:` line with the author's name and email address as the patch gives them, `Date:`, `Subject:`, the commit message, a `---` line, and the diff. The plugin serves the file to everyone who can see the post, so it publishes the author's address, as a mailing list archive does; on a public category, that is everyone. The file has no other header of the email: no `Received:`, `Message-ID`, or `To:`. Addresses in the commit message, such as a `Signed-off-by:` line, are in the file as they are in the post.

The plugin builds the file from the email Discourse keeps with the post each time someone downloads it, so editing the post doesn't change the patch. To stop publishing addresses, turn off `git_patches_public_download`.

## Limits

- The commit message is Markdown in the post, as the body of any email is, so `*word*` shows as emphasis. The diff is in a code block and shows as sent.
- From a sender with an account, Discourse refuses a patch whose post would be longer than the site's `max post length` (32,000 characters by default), as it refuses any email that long. Discourse doesn't check the length of posts from staged users, the accounts it makes for senders it doesn't know.

## Questions, problems, and patches

Ask and report in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches) of the setdef forum, or email `replies+discourse-git-patches@forum.setdef.com`. For a problem, give the Discourse version, the plugin's version (its tag), and, if you can, the patch email with its addresses replaced.

Send a patch with [`git send-email`](https://git-send-email.io) to the same address. The forum runs this plugin, so your patch appears as it would on your own forum, with a download link for `git am`. The repository's GitHub issues are for the maintainers, and its pull requests are off.

## Contributing

After `bundle install`, `bundle exec rspec spec/lib` runs the specs that need no Discourse. `bin/rspec-in-discourse` runs every spec inside Discourse's test image, with Podman or Docker. [CONTRIBUTING.md](CONTRIBUTING.md) has the rest of the rules.

## License

MIT; see [LICENSE](LICENSE).

## How this was made

I use four words for how code and prose comes to exist. Code or prose I wrote, I typed by hand, with nothing generated. Code or prose I wrought, an AI agent generated while I iterated with it, and I reviewed every change before committing it, so I own every diff. Code or prose I requested, an agent built with little or no review from me, but I take ownership of the outcome or product because I tested and iterated. Code or prose I rushed, an agent built with little or no feedback from me, and may or may not be useful (or safe).

All of discourse-git-patches (its code, tests, and documentation, this README included) is rushed: an agent built it from my goals and decisions. In place of review, its specs run inside Discourse before each push and in CI after it. [declare-ai.org](https://declare-ai.org/1.0.0/total.html)
