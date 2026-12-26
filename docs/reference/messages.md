# Messages

Every text that the plugin shows, by where you see it. An admin can change those on posts in **Admin > Site texts**, under names that start with `git_patches`. A post keeps the text that it was made with until Discourse makes its page again.

## On a post

| Text | Meaning |
| - | - |
| "Author:" and a name | The author of the patch, who may not be the person who sent it. The page doesn't have the author's address. |
| "Patch file", and a command | The link opens the [patch file](patch-files.md). The command downloads it and applies it to the clone that you run it in. |
| "This patch was sent by email." | The commit message is empty, or too short or too long for a post. The whole message is in the patch file. |
| "This diff is too long to show here." | The diff has more than 150,000 characters. All of it is in the patch file. |
| "This email has a patch that can't be offered here:", a reason, and "The forum's staff can open the email." | The plugin found a patch, and can't promise a file that makes the same commit. The reasons follow. |

## Reasons that a patch isn't offered

The post says so when the plugin finds a patch, and `git am` might not make the same commit of a file as of the email. Only a patch that is sent again can be offered, except for the last reason. When Git can't read the email, the post has the text above the `---` line.

| Reason | Cause | What the sender does |
| - | - | - |
| "Git doesn't read one patch in it" | Git finds more than one email in the email, or no patch, or a character set that it doesn't know or that the text isn't in. | Sends one commit for each email, with `git send-email`. |
| "Git reads no email address for its author in it" | The `From:` line has no address, or one that Git can't read. | Sets the address with `git config user.email`, gives it to the commit with `git commit --amend --reset-author`, and sends that. For someone else's commit, gives the author with `git commit --amend --author="Ada Example <ada@example.com>"`. |
| "its message, subject, date, or author has characters that a terminal can't show safely" | One of them has a control character, such as an escape, which could make a terminal hide or change what `git am` shows. | Takes the character out of the message with `git commit --amend`, and sends that. |
| "its message, subject, date, or author isn't all UTF-8" | The commit was written in another encoding than the email says, or a file that isn't text is attached before the patch. | Writes the message again in UTF-8 with `git commit --amend`, and sends that with nothing attached. |
| "Discourse may have changed characters in it on arrival, which git send-email --transfer-encoding=quoted-printable prevents" | The email has letters outside ASCII in unencoded form, and the plugin [doesn't know how it arrived](patch-emails.md#emails-that-arent-in-ascii). | Sends the patch again with that option. |
| "Git reads something else in a patch file of it" | Git reads one thing in the email and another in the file that the plugin made of it. | Sends the commit as plain text with `git send-email`, with nothing attached. If that has the same result, [reports it](../README.md#help-and-mistakes). |
| "it is larger than 10 MB" | The patch is larger than the plugin can keep. | Splits the commit, or publishes it in a repository and sends its address. |
| "Git isn't working on the forum's server" | Git is missing, crashed, or took longer than 20 seconds, or the disk is full. | Nothing. The staff [put Git right](../how-to/help-a-sender.md#the-post-says-that-the-patch-cant-be-offered), and save the patch from the email. |

[Send the same version again](../how-to/send-another-version.md#send-the-same-version-again) has the command for a second email.

## On the admin dashboard

| Text | When | What to do |
| - | - | - |
| "Discourse isn't checking who sends email to this forum, so someone could post as one of your members. Find out how to check, and set `email_in_authserv_id`. If another system checks senders before Discourse gets the email, ignore this." | `email_in` is on, a category takes email, and `email_in_authserv_id` is empty. | [Have Discourse go by your mail server's check](../check-senders.md#have-discourse-go-by-your-mail-servers-check). |
| "A category that takes email is set to mirror a mailing list, so Discourse skips the sender check that `email_in_authserv_id` turns on there, and someone could post as one of your members. Read what the check does and doesn't stop." | `email_in_authserv_id` has a name, and a category that takes email mirrors a mailing list. | [Decide what to do about the mirror](../check-senders.md#if-a-category-mirrors-a-mailing-list). |

Neither shows while `git_patches_enabled` or `email_in` is off. On the page **Admin > Problem checks**, they are `git_patches_unchecked_senders` and `git_patches_mirror_skips_sender_check`, and you can ignore them there.

## In an email to the sender

The forum sends this email to a member whose patch it refused because [a limit of Discourse's](patch-emails.md#patches-that-wait) would keep the patch waiting too long. The subject has "Email issue -- Too Many Topics". This is the whole text, for a patch titled "[PATCH 21/25] Greet everyone":

> We're sorry, but the forum didn't post your patch titled [PATCH 21/25] Greet everyone.
>
> You’ve reached the maximum new topics allowed per day. You can create more new topics in 23 hours.
>
> The forum sends an email like this once a day, so other patches of yours may have been refused too. Look for them at https://forum.example.com. When the limit is over, send again those that aren't there.

The second paragraph is Discourse's, and has the limit and how long it lasts. An admin can change the rest in **Admin > Site texts**, under `system_messages.git_patches_limit_reached`. For any other reason to refuse a patch, the sender has [Discourse's answer](discourse-and-email.md#emails-that-discourse-refuses).

## In the log

Discourse keeps these at `/logs`, each with the error that caused it. The email or the post isn't lost in any of them.

| Text | What happened | What to do |
| - | - | - |
| "Failed to read an email as a patch" | Git didn't work, or the plugin failed on an email that arrived. When Git didn't work, the post says so. Otherwise, Discourse posted the email like any other. | If the error is about Git, a disk, or Redis, put that right, and [save the patch](../how-to/save-earlier-patches.md). If not, [report it](../README.md#help-and-mistakes). |
| "Failed to read the email of post ID as a patch" | The same, while the task `git_patches:save` or an upgrade read an old email. The post was left as it was. | The same |
| "Failed to post a patch that waited" | Discourse or the plugin failed on a patch whose turn had come. It's tried again each minute. | If the error is about the database or Redis, put that right. If not, report it. |
| "Failed to answer the sender of a patch" | The forum refused a patch, and couldn't send [the email about it](#in-an-email-to-the-sender). It tries again within the hour. | Put right how the forum sends email. |
| "Failed to draw a post's patch" | The page of a post was made without its patch, which is still saved. | Report it. Once it's fixed, rebuild the HTML of the post, from the wrench in the post's menu. |
| "Failed to remember how an email arrived" | The plugin couldn't note how a delivered email came, most often because Redis failed. If the email isn't in ASCII, its patch may not be offered. | Put Redis right. |

## From the task

[The task `git_patches:save`](save-task.md#what-it-prints) has what it prints.

## In the admin pages

[Settings](settings.md) has the descriptions of the two settings. **Admin > Plugins** describes the plugin as "Posts emails in git format-patch form whole, with the diff in a code block, and offers each patch as a file for git am."
