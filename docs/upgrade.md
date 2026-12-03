# Upgrade

This page is for the forum's admins. The [changelog](../CHANGELOG.md) lists what changes in each version.

## Upgrade the plugin

1. Read the changelog's entries for the versions between yours and the one you are upgrading to.
2. Back up the forum, on the "Backups" page of the admin site.
3. In `/var/discourse/containers/app.yml`, change the version in the plugin's line to the newest in the [list of tags](https://github.com/setdef/discourse-git-patches/tags):

   ```yaml
             - git clone --branch v0.2.0 https://github.com/setdef/discourse-git-patches.git
   ```

4. Rebuild the forum:

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

The plugin stays at that version until you change the line. A rebuild can upgrade Discourse as well, so check [Compatibility](../README.md#compatibility) first, for the versions of Discourse and Git.

## From v0.2.0

v0.2.0 took the diff out of the text of the posts that v0.1.0 had made, and left the commit message there as ordinary text. Discourse shows such text as prose: a straight quotation mark shows as a curly one, an email address becomes a link, and spacing is not kept as the author wrote it.

After the rebuild, within about ten minutes, Discourse starts a job that puts the message of each such post in a code block, as in the post of a new patch, so that Discourse shows it as its author wrote it. The job changes only posts whose text is still exactly the commit message, as v0.1.0 posted it. A post that someone has edited keeps its text. The job records no edit, and runs once. If `git patches enabled` is off, it waits until you turn it on.

## From v0.1.0 or v0.1.1

These versions put the diff in the post's text, and read the original email again for each patch file. Later versions save the patch when it arrives, and show it under the text.

After the rebuild, three things happen by themselves:

- **The setting `git patches public download` becomes `git patches serve files`**, and stays on or off as you had it.
- **Posts with their diff in their text change once.** Within about ten minutes, Discourse starts a job that takes the diff and the author line out of the text of each such post, saves the patch, and shows it under the text. If the rest of the text is exactly the commit message, as v0.1.0 posted it, the job puts the message in a code block, as in the post of a new patch, so that Discourse shows it as its author wrote it. Any other text stays as it is, and the job records no edit. If `git patches enabled` is off, the job waits until you turn it on.
- **Every other post loses the link to its patch file.** v0.1.0 and v0.1.1 showed a "Download this patch" link and a command under each post of a patch. At the same time, Discourse starts a second job, which makes the HTML of each post that still shows them, and has no saved patch, again without them. The text stays, and this job records no edit either. It too waits until you turn on `git patches enabled`.

The first job changes only posts that still have exactly the diff that those versions posted. It leaves the text of other posts as it is. v0.1.0 and v0.1.1 also served patch files for most of those, at addresses that answer with error 404 after the upgrade. The task in [Save the patches of earlier posts](earlier-posts.md) can bring some of the files back. Read that page before you run it.

| Post that the first job leaves | Can the task save its patch? |
| - | - |
| Someone edited its diff, or Discourse cut it at `max post length` | Yes |
| Its email arrived before the plugin was installed, or while it was off | Yes |
| Its email has another part than its plain text, such as an HTML version, which [Git reads too](patch-posts.md#which-emails-become-patches) | Yes |
| It is deleted | Yes, once you restore it |
| Its email has [characters that Discourse may have changed](#posts-that-keep-their-diff) | No |
| Its patch [can't be offered](patches-not-offered.md#reasons-that-a-post-gives) for another reason | No |
| Its email was forwarded, or has a secret key of the forum in it | No |

### Posts that keep their diff

You are affected if people sent patches with characters beyond ASCII in unencoded email, such as a name with "ë" in it. Discourse may have [converted such an email](patches-not-offered.md#characters-that-discourse-may-have-changed) from another character set before it kept the email, and nobody can tell from what it kept. An email that can't have been converted, such as one in plain ASCII or encoded as quoted-printable or base64, isn't affected.

The diff stays in the text of such a post, where people can edit it, and the patch file is gone. Neither job, nor the task, can bring that file back. To list the posts, [run the task without `SAVE=1`](earlier-posts.md#run-it). If someone still needs one of the patches, ask its sender to send it again, with `git send-email --transfer-encoding=quoted-printable`.

To put every post back as it was before the upgrade, restore the backup and the earlier version. You then lose everything that people posted after the backup.

## Remove the plugin

Delete the plugin's line from `app.yml`, and rebuild the forum. New patches are then trimmed like any other email. The posts that have patches keep their text, which is the commit message.

Discourse keeps the HTML of posts, with their diffs, until it makes it again. To take the diffs out of the pages, turn off `git patches enabled` first, and wait until the posts show no diff. The saved patches stay in the database, and come back if you install the plugin again.
