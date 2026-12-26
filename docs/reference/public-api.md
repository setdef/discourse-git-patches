# Public API

This page declares what you can rely on when you write a script against discourse-git-patches, or run a forum with it. Versions follow [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html), and this is the public API that it asks for. No release before 2.0.0 breaks what this page covers.

## What it covers

### Patch files

- **The address.** A post's patch is at `/git-patches/ID.patch`, after the forum's address and its subfolder, if it has one. `ID` is the number of the post in the forum's database, not its place in the topic.
- **Who can open it.** Whoever Discourse lets see the post, and nobody else. A deleted post's patch is open to nobody.
- **The answers.** 200 with the file, as `text/plain`, or 404 when there is no file for whoever asks. [Answers](patch-files.md#answers) says when, and lists the answers that are Discourse's.
- **The commit.** `git am` of the file makes the commit that `git am` of the email makes: the same author, date, message, and changes. A patch for which that isn't so isn't offered.

How the file is written isn't covered, beyond that `git am` can read it. The order of the headers and the encoding can change. So can which patches are offered.

### Settings

- **[`git_patches_enabled`](settings.md#git_patches_enabled),** on by default. While it's off, the plugin does nothing to email, pages, or files, with one exception. A patch that was [waiting for one of Discourse's limits](patch-emails.md#patches-that-wait) when the setting was turned off still becomes a post, as ordinary email does, or is refused with an email to its sender.
- **[`git_patches_serve_files`](settings.md#git_patches_serve_files),** on by default. While it's off, no patch file is served, and no page links to one.

The name, the default, and that meaning are covered. Their descriptions aren't.

### The task

- **`rake git_patches:save`** lists the posts whose patches it would save, and those that it leaves, and changes nothing.
- **`rake git_patches:save SAVE=1`** saves them.

What it prints is for people, and isn't covered.

### Saved patches

A patch that a version has saved can be read by every later version before 2.0.0. After an upgrade, its post still has its diff and its file.

How the plugin stores it isn't covered. Read a patch from its file, and not from the database.

## What it doesn't cover

- the texts, the HTML, and the look of a post
- the names of the plugin's Ruby classes and methods, and its jobs
- what the plugin writes to logs
- what Discourse does, which can change with any version of Discourse

## What a version number means

| Change | The version |
| - | - |
| Something that this page covers changes in a way that could break a script or a forum's setup | The next major version, such as 2.0.0 |
| Something is added or changes, and nothing that this page covers breaks | The next minor version, such as 1.3.0 |
| The plugin needs a later Discourse, and changes nothing that this page covers | The next minor version. The [changelog](../../CHANGELOG.md) says which version to stay on until you upgrade Discourse. |
| Repairs, and nothing else | The next patch version, such as 1.2.4 |

A new major version always means a change to what this page covers.
