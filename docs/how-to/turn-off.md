# How to turn off patches or remove the plugin

This guide shows an admin how to stop showing patches, for a while or for good. Neither deletes a patch: the saved ones stay in the forum's database.

## Turn it off

In the site settings, turn off `git_patches_enabled`.

- Patch files answer with error 404 at once.
- Discourse makes the pages of the posts again, without the diffs. On a forum with many patches, that takes a while. The commit messages stay.
- Discourse treats patches that arrive from now on as ordinary email. It cuts them off before the diff, and refuses one whose commit has only a summary.
- Patches that [wait for a limit to be over](../reference/patch-emails.md#patches-that-wait) are posted in their turn, as ordinary email too.

To get everything back, turn the setting on. For the emails that came in the meantime, [save the patches](save-earlier-patches.md).

## Remove the plugin

1. Turn off `git_patches_enabled` first, as above. If you remove the plugin while it's on, the diffs stay on the pages, over a link that leads nowhere.

2. If members have sent patches in the last hour, wait until that hour is over. A patch that still [waits for a limit](../reference/patch-emails.md#patches-that-wait) when you remove the plugin is lost, and its sender isn't told.

3. Open a few posts with patches, and check that the diffs are gone.

4. On the server, delete the plugin's line from `/var/discourse/containers/app.yml`, and rebuild:

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

If you install the plugin again, turn the setting on. The patches that it had saved are back.
