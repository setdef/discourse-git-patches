# How to upgrade the plugin

This guide shows an admin how to move a forum to another version of the plugin.

1. Read what changed, in the [changelog](../../CHANGELOG.md). Entries that start with **Breaking** ask something of you.

2. Compare your version of Discourse, in **Admin > Dashboard**, with [the one that the plugin supports](../reference/requirements.md). A rebuild can upgrade Discourse as well. To stay on an older Discourse, stay on the version of the plugin that the changelog gives for it.

3. Back up the forum, in **Admin > Backups**.

4. On the server, open `/var/discourse/containers/app.yml`. In the plugin's line, change the version to the one in the last line of this example:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/discourse/docker_manager.git
             - git clone --branch v1.0.0 https://github.com/setdef/discourse-git-patches.git
   ```

   Change only the version. Your file can have the lines of other plugins, and your line for discourse-git-patches can have `sudo -E -u discourse` before `git`, so don't paste the example over your lines.

5. Rebuild the forum:

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

6. Open a post with a patch, and select **Patch file**. You should see the patch, as you did before.

The plugin stays at that version until you change the line. The patches that the forum has saved stay as they are.

To go back, restore the backup and the earlier version. You lose what people posted in between.

After an upgrade from one of the versions that follow, Discourse also changes older posts, once. It starts within about ten minutes, or when you turn on `git_patches_enabled`, if that is off.

## From v0.2.0

v0.2.0 left the commit message of some posts as ordinary text, which Discourse shows with curly quotation marks and without the author's spacing. Discourse gives each such post the text of a new one, with the message in a code block, and doesn't record an edit. It leaves a post whose text somebody has changed.

## From v0.1.0 or v0.1.1

Those versions put the diff in the text of the post, where people could edit it, and made the patch file from the email. Discourse moves each diff out of the text and saves the patch, and doesn't record an edit. The setting `git_patches_public_download` becomes `git_patches_serve_files`, and keeps its value.

Discourse changes only posts that still have the diff exactly as those versions posted it. From the others, it takes the link "Download this patch", because those files are gone. [The task that saves earlier patches](save-earlier-patches.md) can bring some of them back:

| Post that Discourse leaves | Can the task save its patch? |
| - | - |
| Someone changed its diff, or the diff was cut off because it was too long for a post | Yes |
| Its email arrived before the plugin was installed, or while it was off | Yes |
| Its email has more than plain text, such as an HTML version | Yes |
| It's deleted | Yes, once you restore it |
| Its email has letters that Discourse [may have changed on arrival](../explanation/files-and-commits.md#letters-that-change-on-the-way), such as "ë" | No |
| Its patch can't be offered for [another reason](../reference/messages.md#reasons-that-a-patch-isnt-offered) | No |
| Its email was forwarded, or quotes one from the forum | No |

A diff that stays in the text of a post can be edited like the rest of it. If someone still needs such a patch, ask its sender to send it again.
