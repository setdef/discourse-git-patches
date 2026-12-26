# Patch files

A patch file is a patch in the form that `git format-patch` writes, for `git am`. Each [patch post](patch-posts.md) whose patch is offered has one, while `git_patches_enabled` and `git_patches_serve_files` are on.

## Address

```text
https://forum.example.com/git-patches/ID.patch
```

`ID` is the number of the post in the forum's database, not its place in the topic. The link **Patch file** on the post has the address. On a forum in a subfolder, the address has the subfolder before `/git-patches/`.

## Who can open a patch file

Anyone who can see the post. Discourse knows who asks by the browser's login or by an API key, as for its other pages.

`curl` alone is a visitor with no account. To open a patch file that only members can see, send one of Discourse's API keys, in the headers `Api-Key` and `Api-Username`:

```sh
curl -fsSL -H "Api-Username: ada" -H @key https://forum.example.com/git-patches/42.patch | git am
```

Here the file `key` has one line, `Api-Key: ` and the key, which keeps the key out of the list of running programs. An admin makes keys in **Admin > API keys**. A read-only key is enough, and a key with granular scopes doesn't work.

## Answers

| Status | When |
| - | - |
| 200 | The post has a patch that is offered, and whoever asks can see the post. |
| 404 | In every other case: there is no such post, the post has no patch or one that isn't offered, it is deleted or hidden, whoever asks can't see it, the forum is for members only and nobody is logged in, or one of the two settings is off. The answers don't tell these apart. |
| 302 | A member is logged in and has something to do first, such as to set up the second factor that the forum requires. |
| 403 | The API key isn't valid, or may not open this address. |

Discourse's limits on requests apply too, and answer with 429.

An answer with 200 has these headers:

| Header | Value |
| - | - |
| `Content-Type` | `text/plain; charset=utf-8`, so that a browser shows the file and never runs it |
| `Content-Disposition` | `inline`, with the name `ID.patch` |
| `Cache-Control` | Has `no-store` |
| `X-Content-Type-Options` | `nosniff` |

The address answers `GET` and `HEAD`.

## Contents

```text
From: Ada Example <ada@example.com>
Date: Tue, 3 Nov 2026 10:00:00 +0000
Subject: [PATCH] Greet everyone

From: Ada Example <ada@example.com>

A greeting is for each person in the room.
---
 greeting.txt | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/greeting.txt b/greeting.txt
index e965047..991915b 100644
--- a/greeting.txt
+++ b/greeting.txt
@@ -1 +1 @@
-Hello
+Hello, everyone
```

- **Headers.** `From:` has the author's name and email address, `Date:` the date in the email, which `git send-email` sets to the time of sending, and `Subject:` the subject as it was sent. A header that the patch has no value for is left out. The email's other headers, such as `To:` and `Message-ID:`, aren't in the file, so `git am --message-id` adds nothing to the commit.
- **Message.** The author's `From:` line again, and the commit message without its summary. A commit with only a summary has neither.
- **Changes.** The `---` line and everything after it, byte for byte.

When the changes have bytes that aren't UTF-8, a carriage return, or a NUL, the whole file is in ASCII, encoded as quoted-printable, with the headers `MIME-Version:`, `Content-Type:`, and `Content-Transfer-Encoding:`. `git am` decodes it. `git apply` and `patch` don't.

## The commit it makes

`git am` of the file makes the commit that `git am` of the email makes, with the same author, date, message, and changes. The plugin has Git read both, and offers the file only when Git reads the same in them.

`git am` can still refuse the patch, as it can refuse the email, when the patch doesn't fit the branch.
