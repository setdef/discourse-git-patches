# Set up a category for patches

Start with [Getting started](../README.md#getting-started), which covers incoming email, the category's address, and the first patch. This page has the choices that come after, for the forum's admins.

## Who may send patches

Discourse treats members and strangers differently, and the stranger can have the easier time.

A member may send a patch when they are in a group that the site setting `email in allowed groups` has. By default, those are admins, moderators, and trust level 2. A stranger, with no account, may send one when the category's settings have "Accept emails from anonymous users with no accounts" turned on. Discourse then makes a staged account for them, which it does only while `enable staged users` is on. In a category that mirrors a mailing list, Discourse doesn't look at groups at all.

With strangers allowed and the default groups, someone who signs up for your forum can no longer send patches until they reach trust level 2. To avoid that, add trust level 0 to `email in allowed groups`.

Discourse applies its rules for topics to a member's patch. By default, it refuses one whose title is shorter than 15 characters, or is the same as another topic's. A member who sends a patch again [gives it a version number](send-patches.md#send-a-new-version).

## Series of patches

Git sends a series as several emails, where each patch is a reply to the first email. Discourse refuses such replies while `reply by email enabled` is off. While it is on, Discourse makes a topic of each patch, because it looks for a reply's topic only by a secret key that these emails don't have. Members and readers can tell them apart by their titles, such as "[PATCH 2/3] Document the greeting".

There are two ways to have a series in one topic, and each gives up a protection. Set up [sender checks](check-senders.md) before either one.

You can turn off the site setting `find related post with key`. Discourse then takes a reply from any email that answers one it made a post from or sent, anywhere on the forum, with no secret key and from people with no account. Someone who forges an address can then reply as a member, unless the sender checks stop them.

Or you can turn on "Category mirrors a mailing list" for that category alone. Discourse then skips its checks for email sent there, the [sender check](check-senders.md#a-category-that-mirrors-a-mailing-list-skips-the-check) among them. Choose this only if something checks senders before Discourse does.

## Review before posting

To have staff approve patches, set "Require moderator approval of new topics for..." to "Everyone" in the category's moderation settings, and the same choice for replies, where patches can be replies. Discourse posts those from admins and moderators at once.

The review queue shows a patch's commit message and not its diff. Choose the envelope icon beside the title to read the whole email. When you approve the post, its patch is shown and offered as any other.

Discourse checks a post's title and text, so it finds a watched word in a commit message. It finds none in a diff or in an author's name, because they aren't in the text.

## Patches sent to a group

A patch that someone sends to a group's incoming address becomes a private message to that group, with the diff under it. Only the people in the message can open the patch file.

## Patch files

Each patch file has the author's name and email address. To show diffs and serve no files, turn off `git patches serve files`. The addresses in a commit message, such as those on `Signed-off-by:` lines, are in the post's text either way.

On a forum where visitors have to log in, and in a private category, readers [save the file in their browser](apply-patches.md#on-a-forum-where-you-have-to-log-in), because the command under a diff gets nothing.
