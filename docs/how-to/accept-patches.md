# How to set up a forum that takes patches

This guide shows an admin how to install discourse-git-patches, open a category to patches, and send one through it.

You need:

- a Discourse forum that you can rebuild, with the [version of Discourse](../reference/requirements.md) that the plugin supports
- email that reaches the forum, through [direct delivery](https://meta.discourse.org/t/49487) or [POP3 polling](https://meta.discourse.org/t/14003)
- a backup of the forum, from **Admin > Backups**

## Install the plugin

1. On the server, open `/var/discourse/containers/app.yml`, the file that Discourse is built from. Add the last line of this example below the line for `docker_manager`, with the same indentation:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/discourse/docker_manager.git
             - git clone --branch v1.0.0 https://github.com/setdef/discourse-git-patches.git
   ```

   The other lines are in your file already, and the lines of other plugins can be there too. If the line for `docker_manager` has `sudo -E -u discourse` before `git`, put that in your line too. [Discourse's guide to plugins](https://meta.discourse.org/t/19157) has more about `app.yml`.

2. Rebuild the forum. It's offline for some minutes.

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

3. On the forum, open **Admin > Plugins**. The plugin is in the list, and it's on.

## Check senders before you let strangers in

Until you tell Discourse otherwise, it believes the sender that an email gives. Anyone could post as one of your members. Follow [How to check who sends your forum's email](../check-senders.md) before you publish the address.

## Open a category to email

1. In the site settings, turn on `email_in`. Discourse shows the names of settings with spaces, as "email in", and finds them either way.

2. Make a category for patches, or edit one. On its **Settings** tab, under **Email**, enter an address for **Custom incoming email address**, such as `patches@forum.example.com`. Your mail server has to accept email for it.

3. Choose who may send patches:

   | To take patches from | Do this |
   | - | - |
   | People with no account | On the category's **Settings** tab, turn on **Accept emails from anonymous users with no accounts**. |
   | Every member | In the site settings, add `trust_level_0` to `email_in_allowed_groups`. By default, it has only staff and members at trust level 2 or higher. |

   Do both to take patches from everyone. With the first alone, someone with no account can send a patch, and a new member can't.

## Let a series arrive whole

Git sends the patches of a series as answers to the first one. A forum with Discourse's default settings refuses every one of those answers. Pick what fits your forum:

| Choice | What a series becomes | What else it changes |
| - | - | - |
| Turn on `reply_by_email_enabled` | A topic for each patch | Members can answer posts by email. Discourse needs an address for it in `reply_by_email_address`. |
| Turn on **Category mirrors a mailing list** in the category's settings | One topic, with a post for each patch | Discourse stops checking senders there, and stops emailing answers to people with no account. Choose it for a real mirror. |
| Leave both off | A topic for each patch, if the sender uses `--no-thread` | Tell senders to use it, and expect some to forget. |

Members who aren't staff can start a topic every 15 seconds, and 20 in a day. The patches of a series wait for their turn, so members can send one all at once. A patch over the day's limit is refused, and its sender gets an email that says so. If your project has longer series, raise `max_topics_per_day`, which counts topics written on the site too.

There's a third way to have one topic: turn on `reply_by_email_enabled`, and turn off `find_related_post_with_key`. It weakens the whole forum, because anyone can then answer by email as the member whose address they write. If you choose it, have [senders checked](../check-senders.md) first.

## Have staff approve patches

To see each patch before your readers do, open the **Moderation** tab of the category's settings. Set **Require moderator approval of new topics for...** to **Everyone**, and the same for replies if patches can be answers.

Patches then wait in the review queue. It shows the commit message, and the envelope beside the title opens the whole email, with the diff. Discourse posts a patch from an admin or a moderator at once, so this doesn't stop an email that is forged in their name.

## Try it

1. From an address with no account on the forum, [send a patch](send-a-patch.md) to the category's address.

2. Open the category. The patch is a topic with the commit message, the diff, and a line that starts with **Patch file**.

3. Run the command on that line in a clone of the project that the patch is for. It makes the commit.

If a step fails, see [How to help someone whose patch didn't arrive](help-a-sender.md).

## Tell people how to send

Pin a topic in the category that has the category's address, says whether people need an account, and says whether to use `--no-thread`. Link it to [How to send a patch to a forum](send-a-patch.md).

Tell them that a patch file has its author's email address in it, and that anyone who can see the post can open the file. Addresses in a commit message, such as those on `Signed-off-by:` lines, are on the page too. If your forum can't publish addresses, turn off [`git_patches_serve_files`](../reference/settings.md#git_patches_serve_files).
