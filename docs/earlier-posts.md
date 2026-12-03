# Save the patches of earlier posts

The plugin shows the patches of emails that arrive while it is on. Emails that arrived before that have posts that Discourse trimmed, with no diff and no patch file. The task `git_patches:save` reads the original emails of those posts, and gives each post its patch.

This page is for the forum's admins. Most posts that v0.1.0 and v0.1.1 made don't need it, because Discourse [saves their patches after an upgrade](upgrade.md#from-v010-or-v011).

> [!WARNING]
> You can't undo this task. It publishes diffs, and patch files with authors' email addresses, in old topics. Nothing takes them out again but deleting posts or restoring a backup of the whole forum.

## What the task does

For each post that it finds, the task:

- **Shows the author's name and the diff** from the original email, under the post.
- **Offers a patch file**, while `git patches serve files` is on. It has the author's name and address, the commit message, and the diff.
- **Leaves the post's text as it is**, with one exception. When the text has exactly the diff of the email, as v0.1.0 and v0.1.1 posted it, the task takes that diff out of the text, and the author line with it, and the diff is shown under the text. If what is left is exactly the commit message, as v0.1.0 posted it, the task puts the message in a code block, as in the post of a new patch, so that Discourse shows it as its author wrote it. It records no edit for that, and the topic doesn't move up in any list. A diff that someone edited stays in the text, and the one from the email is shown as well.

Three consequences matter to the people who sent those emails:

- **What Discourse trimmed becomes public.** That is the diff, and also anything else after the `---` line, such as notes and an email signature.
- **Their addresses become public where their posts are.** Discourse doesn't show readers a sender's address.
- **What staff removed by editing comes back.** If someone edited a name, a password, or a line of the diff out of a post, the patch and its file still have it, because they come from the email.

## Which posts it finds

It finds every post that has all of these:

- It was made from an email, and Discourse still has that email.
- The email has a patch that [can be offered](patches-not-offered.md).
- The post has no saved patch. A post that says why its patch isn't offered counts as having one, unless the reason is that Git wasn't working.
- It is an ordinary post, so not a whisper, and nobody has deleted it.

That includes hidden posts, and posts in private categories and private messages. Only the people who can see such a post can see its patch. It passes over emails that were forwarded, and emails with a secret key of the forum in them. It passes over posts of accounts that were anonymized, because Discourse deleted their emails.

The task takes all of the posts that it finds or none of them. To leave a post out, delete it first.

### Posts that it leaves as they are

When a post's email has a patch that can't be offered, the task lists the post with [the reason](patches-not-offered.md#reasons-that-a-post-gives), and changes nothing in it.

One reason is that Discourse may have [changed characters in the email](patches-not-offered.md#characters-that-discourse-may-have-changed), such as the "ë" in a name. To have the patch of such a post, ask its sender to send it again, in the way that the reason says.

## Run it

1. Make sure that `git patches enabled` is on. Decide whether `git patches serve files` should be, because the files can be opened as soon as the task saves them. Turn it off to show the diffs and serve no files. Turning it on later serves all of them.

2. On your server, go into the forum's container:

   ```sh
   cd /var/discourse
   ./launcher enter app
   ```

3. List the posts. This changes nothing:

   ```sh
   rake git_patches:save
   ```

   For each post, the task prints its address and the first line of its commit message, and then how many there are. For each post that it [leaves as it is](#posts-that-it-leaves-as-they-are), it prints the address and the reason.

4. Read the list. Open the posts that you don't know, and delete any that should have no patch.

5. Make a backup of the forum, on the "Backups" page of the admin site, and download it. Restoring it puts the whole forum back to that moment, so you lose everything that people post after it.

6. Save the patches:

   ```sh
   rake git_patches:save SAVE=1
   ```

   The task lists the posts again, and says at the end how many patches it saved. If it stops before the end, run it again: it passes over the posts it has done.

7. Open some of the posts and look at what they show.

If you find something that should not be public, [take that patch down](take-down.md).
