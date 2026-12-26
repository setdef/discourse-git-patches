# How to take down a patch

This guide shows a forum's staff how to remove a patch that shouldn't be on the forum, or the name and address of someone who wants them gone.

## Remove a patch

Delete the post, or the topic if the patch is its first post. From then on, the patch file answers with error 404, to staff as well, and readers don't see the diff. If you restore the post, the patch is back.

If somebody moved the first post of a topic to another topic, Discourse copied it. Delete the post that it left behind as well.

To take a patch off the page only for now, hide the post. Staff and the post's owner can still open its file.

> [!WARNING]
> Editing the post doesn't remove anything from the patch. The diff and the file come from a copy that nobody can edit. You also can't remove one line of a patch. If only part of it is wrong, delete the post, and ask the sender for [another version](send-another-version.md).

If the patch has a password or a key in it, have its owner change it. The forum may have emailed the diff to members already.

Staff can still see a deleted post, with its diff and its email. If that is too many people, an admin can remove it for good:

1. In the site settings, turn on `can_permanently_delete`.
2. Delete the post. Wait five minutes, or ask another admin to go on.
3. Open the deleted post, and choose **Permanently delete** in its menu. For a topic, first do this for each of its answers.
4. Turn the setting off again.

Discourse still has the email in **Admin > Email logs**, and the post in the backups that you've made. [Anonymizing the sender](#remove-a-persons-name-and-address) takes the email out of the logs.

## Remove a person's name and address

Open the person in **Admin > Users**, and select **Anonymize User**. This works for someone with no account too, because Discourse made one when their email came. You can't undo it.

The account gets a name such as `anon48981093`. The patches that the person wrote and sent then have that name and an address that leads nowhere, on the page and in the file, and Discourse erases their emails. The diffs and the files stay.

These keep the old name:

- **The text of a message or a diff,** such as a `Signed-off-by:` line. To remove that, [remove the patch](#remove-a-patch).
- **Patches that another account sent for them,** or that they sent from another address than the author's. That goes for an account that you merged into theirs, too. Search the forum for the person's name, and remove those patches one by one. The search doesn't find an address that is only in a patch file.

## Stop offering files

To keep the diffs on the pages, and publish no addresses, turn off `git_patches_serve_files`. The files answer with error 404 at once, and the line with the link goes from each post as Discourse makes its page again.
