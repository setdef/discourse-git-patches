# Take a patch down

This page is for the forum's admins and moderators, when a patch has to go, or when someone asks for their name or address to be removed.

Editing a post doesn't change its patch. Nothing on the forum changes part of a patch: you take all of it down, or you leave it. If one line of it shouldn't be public, take the patch down and ask for another.

## Choose how to take it down

| To | Do this | Who can still open the patch |
| - | - | - |
| Remove one patch | Delete its post | Nobody. Staff can still see the deleted post with its diff, and can restore it, which brings the patch back. |
| Remove one patch for now | Hide its post | Staff, the post's owner, and groups that may see hidden posts |
| Remove it from the database | Delete its post, then [delete it permanently](#delete-it-permanently) | Nobody |
| Serve no patch files, and keep the diffs | Turn off `git patches serve files` | Nobody can open the files. Everyone who can see a post still sees its diff. |
| Show no diffs and serve no files | Turn off `git patches enabled` | Nobody, until you turn it on. Discourse then trims new patches like any other email. |

The sender can take down a patch by deleting their post, if it is a reply. If it started a topic, they can delete the topic in its first 24 hours, while nobody else has posted in it. The patch file is gone at once, and the diff leaves the page when Discourse has drawn the post again. The patch of a reply comes back if they undo that.

Delete the first post of a topic by deleting the topic. If someone moved the first post to another topic, Discourse made a copy of it, so delete the post it left behind as well.

What the forum already sent out stays out: emails about the post, copies that people saved, and commits that people made with the patch.

### Delete it permanently

A deleted post stays in the database with its patch and the email it came from. To remove them, an admin turns on the site setting `can permanently delete`, opens the deleted post, or the deleted topic for a first post, and chooses "Permanently delete". For a topic, that comes after its replies are permanently deleted. Discourse makes the admin who deleted a post wait five minutes before they can do that, but another admin can do it at once.

Discourse also keeps its record of the email it received, which has the patch in it. Neither the plugin nor deleting the post removes that record.

## Anonymized accounts

When an admin anonymizes an account, the plugin replaces the author of each patch that the account sent as its author, in deleted posts too. The author is then the account's new name, such as `anon12345678`, and an address such as `anon12345678@anonymized.invalid`, both in the post and in the patch file. Discourse deletes the account's original emails.

Four things don't change:

- **The commit message**, in the post's text and in the patch file. A line such as `Signed-off-by: Ada Example <ada@example.com>` stays in both.
- **The diff**, with any name or address in it.
- **Patches that the account sent for someone else.** The author in them is another person.
- **Patches that credit the person and that another account sent**, or that they sent from another address than the author's.

To find these, search the forum for the person's name and address. The search finds text in diffs. It doesn't find an address that is only in a patch file, so look at the patches that others sent for that person. Take each one down as the rest of this page says.

Anonymizing an account that another account was [merged](patch-posts.md#known-limits) into doesn't reach the patches of that other account.
