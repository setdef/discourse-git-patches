# How to show the patches of earlier emails

This guide shows an admin how to give a diff and a patch file to posts whose emails arrived before the plugin was installed, while it was off, or while Git wasn't working.

> [!WARNING]
> You can't undo this, except by deleting posts or restoring a backup of the whole forum. It publishes what readers of those topics haven't seen:
>
> - the diffs, and whatever else came below the `---` line, such as an email signature
> - the email addresses of the authors, in the patch files
> - anything that staff have edited out of a post since, such as a password, because the patch comes from the email

1. Check that `git_patches_enabled` is on.

2. On the server, list the posts. This changes nothing:

   ```sh
   cd /var/discourse
   ./launcher enter app
   rake git_patches:save
   ```

   Each line has the address of a post and the summary of its patch. The posts whose patches can't be offered are in the list too, with the reason. The last lines say how many there are of each.

3. Open the posts that you don't know. The task takes all of them or none, so delete any post that should have no patch.

4. If you'd rather not publish the authors' addresses, turn off `git_patches_serve_files` before you go on. It turns off the files of all patches, old and new.

5. Back up the forum, in **Admin > Backups**.

6. Save the patches:

   ```sh
   rake git_patches:save SAVE=1
   ```

7. Open a few of the posts. Each has its diff under the text that it had. The task leaves the text as it is, unless the text has the whole diff as an early version of the plugin posted it, or is the commit message as v0.1.0 posted it.

If the task stops before the end, run it again. It passes over the posts that have a saved patch. [The task `git_patches:save`](../reference/save-task.md) has its rules and everything that it prints.
