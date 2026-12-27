# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-27

### Changed

- From this version on, you can rely on the [public API](https://github.com/setdef/discourse-git-patches/blob/v1.0.0/docs/reference/public-api.md) until 2.0.0: the address of a patch file, who can open it, and its errors; that `git am` of the file makes the commit that `git am` of the email makes; the two site settings; `rake git_patches:save`; and that a saved patch stays readable after an upgrade. A release that breaks one of these is a new major version.
- A release that needs a later Discourse, and changes nothing in the public API, is a minor version. Its entry here says which version to stay on until you upgrade Discourse.
- An older minor version can get fixes too, such as 1.0 once 1.1 is out. [Supported versions](https://github.com/setdef/discourse-git-patches/blob/v1.0.0/SECURITY.md#supported-versions) says which versions do.

### Fixed

- The patches of a series that a member sends all at once are all posted, in the order in which they were sent. Discourse takes a topic every 15 seconds from a member, and lost each patch that came sooner, without telling anybody. Such a patch now waits for its turn. Meanwhile, it's on the **Received** tab of the email logs, and not on the **Rejected** tab. When the forum works on several patches of a member at the same moment, any one of them can be the first, and the others follow in order. A patch that was waiting still gets its turn after a restart, and after you turn `git_patches_enabled` off. A forum that was down for longer than 50 minutes can refuse it.
- A member's patch past Discourse's limit on topics in a day, or one that would wait longer than 50 minutes for any limit, is refused with an email to the member that says why. A member has one such email in a day. The patch used to be lost without a word.
- A member's patch is posted when it has the message of another that they sent in the last five minutes, and other changes. Discourse went by the message alone. It refused a second version that came soon after the first, and every patch but the first of a series whose patches have one message. It still refuses a patch with the same message and the same changes, and one whose title another topic has, so send a second version with `-v2`.

## [0.3.0] - 2026-12-26

### Changed

- **Breaking:** Discourse 2027.1.0-latest is the version that the plugin supports. For v0.2.1, it was 2026.12.0-latest. If your forum stays on 2026.12.0-latest, install v0.2.1.

## [0.2.1] - 2026-12-03

### Fixed

- `rake git_patches:save` without `SAVE=1` lists each post once, and its summary once. It listed everything twice.
- After an upgrade from v0.1.0 or v0.1.1, a post whose patch isn't saved no longer shows the "Download this patch" link of those versions, which answered with error 404. Once, while the plugin is on, Discourse makes the HTML of each such post again, and changes nothing in its text.
- After an upgrade, a post that v0.1.0 made shows its commit message as its author wrote it, in a code block, as the post of a new patch does. v0.2.0 left the message as ordinary text, which Discourse showed with curly quotation marks, with addresses as links, and without the author's spacing. Once, while the plugin is on, Discourse changes the text of each such post whose text is still exactly that message, and records no edit. [Upgrade](https://github.com/setdef/discourse-git-patches/blob/v0.2.1/docs/upgrade.md#from-v020) says which posts change.

## [0.2.0] - 2026-12-02

### Added

- The patch is kept apart from the post's text, like an attachment, and shown under it. No one can edit it, and it stays when the email it came in is erased.
- `rake git_patches:save` shows the patches of emails that arrived before the plugin was installed. It changes old topics, and publishes the authors' addresses in their patch files, so it lists the posts first. It also lists the posts whose emails have patches that can't be offered, with the reasons.
- A warning on the admin dashboard while Discourse checks no sender of email to the forum, and another when a category that takes email is a mailing list mirror, where Discourse skips the check. [Check who sends your forum's email](https://github.com/setdef/discourse-git-patches/blob/v0.2.0/docs/check-senders.md) says what to do.
- A post that says why a patch that arrived can't be offered, such as that Git reads no address for its author, or that Discourse may have converted the email from another character set. Discourse trimmed such an email, or refused it as empty, or posted a download that differed from what its author sent.

### Changed

- **Discourse 2026.12.0-latest is the version that the plugin supports.** For v0.1.1, it was 2026.11.0-latest.
- **Git 2.47 or later has to be on the forum's server**, as it is in Discourse's Docker image. The plugin has Git read each patch email, in the sandbox that Discourse runs image programs in, where the server has Landlock. It offers the patch only when Git reads the same commit in the email and in the patch file.
- Git reads every part of an email. The text of an HTML version or an attachment is in the commit message, or below the diff, as it is for `git am`.
- A post's text has the commit message and not the diff. Nor is the diff in the plain-text version of the emails that Discourse sends about a post, in the review queue, or where Discourse looks for watched words.
- A post has the sentence "This patch was sent by email." when its commit message alone is too short or too long for a post.
- Once, after the upgrade, while the plugin is on, Discourse moves the diff out of the text of posts that v0.1.0 and v0.1.1 made. [Upgrade](https://github.com/setdef/discourse-git-patches/blob/v0.2.0/docs/upgrade.md#from-v010-or-v011) lists the posts that it leaves as they are, and the patch files that are gone. Files are no longer served for emails that arrived before the plugin was installed, or while it was off, until you run `rake git_patches:save`.
- A patch in an email with unencoded characters that [Discourse may have changed](https://github.com/setdef/discourse-git-patches/blob/v0.2.0/docs/patches-not-offered.md#characters-that-discourse-may-have-changed), such as the "ë" in a name, isn't offered, unless the email came over POP3 or direct delivery. With direct delivery, the plugin remembers [how such an email arrived](https://github.com/setdef/discourse-git-patches/blob/v0.2.0/docs/patches-not-offered.md#what-the-plugin-remembers-of-email), and keeps none of it. `git send-email --transfer-encoding=quoted-printable` sends the patch without them.
- A forwarded patch isn't offered. Discourse does with the email what it does with any that is forwarded, as `forwarded emails behaviour` is set. v0.1.1 posted the patch whole, and credited it to the person who forwarded it.
- Turning `git_patches_enabled` or `git_patches_serve_files` on or off changes the posts of patches, without waiting for Discourse to cook each again.
- `git_patches_public_download` is named `git_patches_serve_files`, and keeps its value. The note's link reads "Patch file", and opens the file as plain text.
- The command under a post is `curl -fsSL … | git am`. With `-f`, `curl` passes nothing to `git am` when the forum answers with an error, where `git am` used to stop halfway on the error page.
- A patch of any length up to 10 MB is taken. The page shows the diffstat and a notice in place of a diff longer than 150,000 characters. Discourse refused a patch longer than a post from a member, and cut it short from anyone else.
- The page shows a symbol in place of a control character in a diff, such as `␛` for an escape, and "�" for bytes that aren't UTF-8.
- When a line of the message is one that Git takes for the start of the diff, the post's message ends before it, as the commit's does, and the diff starts there.
- A patch file has the author's `From:` line above the commit message as well as in its headers.
- The post of a patch has no author line when `git am` would record the author's address in place of the name.
- When an admin anonymizes an account, the author of the patches that it sent as their author becomes the account's new name and address.

### Fixed

- A patch to a file that isn't in UTF-8 changes the file as it was sent. Its download had the file's letters in other bytes. Such a patch file is all in ASCII, encoded as quoted-printable.
- A patch to a file with CRLF line endings keeps them. Its download used to change them to LF, and a carriage return inside a line to a line break.
- A no-break space in a diff, and others that Discourse changes in a post's text, stay as they were sent.
- Discourse trims an email that the plugin can't read, or has an error on, like any other. The email used to be refused.
- `git am` makes the same commit of a patch file as of the email, whatever mail programs and mailing lists did to it. The commit could have another message when the email had an HTML version first, or a subject encoded twice.
- A patch in an email with `format=flowed` is read as `git am` reads it.
- An encoded name or subject in an in-body header (`=?UTF-8?Q?…?=`) is shown decoded.
- The first line of a commit message keeps its indentation.
- A name in parentheses, or with a nickname in quotes or a comment, is the author that `git am` records.
- The link under a post opens the patch file. Discourse's app used to look for a page of the forum at that address.
- A patch file on a forum for members only answers 404 to a visitor, instead of sending `git am` the login page.

### Security

- A patch above or under a quoted notification from the forum no longer publishes the keys of the unsubscribe link and reply address that the notification was sent with, however a mail program has rewritten them. Discourse trims such an email like any other.
- `git am` makes one commit of a patch file, with the author, message, and changes of the patch. A patch written to deceive could credit another author, or change a file where the post showed the commit message.
- When the sender deletes their post, its patch file is gone. It used to be served until Discourse deleted the post.
- The plugin reads an email once, when it arrives, and for 20 seconds at most. It used to read the email again for each download of its post.
- A patch whose message, subject, author, or date has a control character, which some terminals obey, isn't offered.

[Unreleased]: https://github.com/setdef/discourse-git-patches/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/setdef/discourse-git-patches/releases/tag/v1.0.0
[0.3.0]: https://github.com/setdef/discourse-git-patches/releases/tag/v0.3.0
[0.2.1]: https://github.com/setdef/discourse-git-patches/releases/tag/v0.2.1
[0.2.0]: https://github.com/setdef/discourse-git-patches/releases/tag/v0.2.0
