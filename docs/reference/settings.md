# Settings

Discourse shows the names of settings with spaces, such as "git patches enabled".

## The plugin's settings

Both are in the site settings, under **Git patches**. An admin can change them at any time, without a restart.

### `git_patches_enabled`

| | |
| - | - |
| Default | on |
| On | The plugin saves the patch in each [patch email](patch-emails.md) that arrives, and shows it on the [post](patch-posts.md). |
| Off | The plugin does nothing, except for patches that were [waiting](patch-emails.md#patches-that-wait) when you turned it off. It still gives each of them to Discourse in its turn. Discourse trims patches like any other email, pages have no diffs, and patch files answer with 404. |

Turning it off doesn't delete any saved patch. Turning it on shows the saved ones again, and doesn't save those of emails that came while it was off. [The task `git_patches:save`](save-task.md) does.

The site settings describe it so: "Save the patch in each incoming email that git am can apply, and show its diff under the post. When off, Discourse trims these emails like any other, shows no diffs, and serves no patch files. The plugin then does nothing, except to give Discourse the patches that were waiting for one of its limits to be over."

### `git_patches_serve_files`

| | |
| - | - |
| Default | on |
| On | Each patch has a [patch file](patch-files.md) that anyone who can see the post can open. Under the diff are a link to it and the command that applies it. |
| Off | Patch files answer with 404, and posts have neither the link nor the command. The diffs stay. |

A patch file has the author's email address in it, which the page never shows.

The site settings describe it so: "Serve each patch as a file for git am, to anyone who can see its post, and show a link and the command that applies it under the diff. The file has the patch author's name and email address."

### When a change shows

The files answer by the settings at once. After a change to either setting, Discourse makes the page of each post with a saved patch again, in the background, after more urgent work.

## Settings of Discourse that matter to patches

The defaults are Discourse's.

| Setting | Default | What it does to patches |
| - | - | - |
| `email_in` | off | When off, Discourse refuses email to categories. |
| `email_in_allowed_groups` | Staff, and trust level 2 or higher | Members outside these groups can't start a topic by email. |
| `email_in_authserv_id` | empty | The name of the mail server whose [check of senders](discourse-and-email.md#the-check-of-senders) Discourse goes by. |
| `reply_by_email_enabled` | off | When off, Discourse refuses a patch sent as an answer to another, except in a category that mirrors a mailing list. |
| `find_related_post_with_key` | on | When off, a patch sent as an answer to another becomes an answer in its topic, if `reply_by_email_enabled` is on. Discourse then lets anyone answer as the member whose address they write. |
| `enable_staged_users` | on | When off, people with no account can't send patches. |
| `rate_limit_create_topic` | 15 seconds | A member's patch that would start a topic sooner than this after their last one [waits](patch-emails.md#patches-that-wait). |
| `max_topics_per_day` | 20 | A member's patch past this is refused, unless they can start another topic within the hour. |
| `max_topics_in_first_day`, `tl1_max_topics_in_first_day` | 3, 6 | The same, for a member at trust level 0 or 1 whose account is less than a day old |
| `unique_posts_mins` | 5 minutes | A member's patch is refused when they posted one with [the same message and the same changes](patch-emails.md#patches-with-the-same-message) sooner than this before. |
| `min_topic_title_length` | 15 | Members' patches with a shorter subject are refused. |
| `min_first_post_length`, `min_post_length` | 20 | A shorter commit message has "This patch was sent by email." under it. |
| `max_post_length` | 32,000 | A longer commit message isn't shown. The diff has [another limit](patch-posts.md#where-the-page-differs-from-the-patch). |
| `maximum_recipients_per_new_group_email` | 10 | An email to more people is refused. |
| `forwarded_emails_behaviour` | hide | What becomes of a forwarded patch, which the plugin never takes. |
| `view_raw_email_allowed_groups` | Admins and moderators | Who can open the email of a post |
| `delete_removed_posts_after` | 24 hours | How long after its author deletes a post Discourse deletes it. |

In a category's settings:

| Setting | Default | What it does to patches |
| - | - | - |
| **Custom incoming email address** | empty | The addresses that the category takes email at, separated by a vertical bar |
| **Accept emails from anonymous users with no accounts** | off | Lets people with no account send patches |
| **Category mirrors a mailing list** | off | [Makes a mirror of the category](discourse-and-email.md#a-category-that-mirrors-a-mailing-list). |

`trim_incoming_emails`, `strip_incoming_email_lines`, `incoming_email_prefer_html`, `always_show_trimmed_content`, and the limits on links, images, and mentions change nothing about a patch post.
