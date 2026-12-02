# When a patch isn't offered

Sometimes a post has no diff and no patch file. Look at the end of the post:

- If it says that the email has a patch that can't be offered, find the reason in [Reasons that a post gives](#reasons-that-a-post-gives).
- If it says nothing, see [A post with no diff and no reason](#a-post-with-no-diff-and-no-reason).
- If it has a diff and no command, the forum serves no patch files, and the patch needs no change.

To fix a patch, its sender changes it and [sends it as a new version](send-patches.md#send-a-new-version), as in `git send-email -v2 -1`.

## Reasons that a post gives

The plugin offers a patch only when `git am` would make the same commit of the file as of the email. When something stands in the way, the post has the commit message, and a sentence like this one:

> This email has a patch that can't be offered here: its message, subject, date, or author isn't all UTF-8. The forum's staff can open the email.

When Git can't read the email, the message is the email's plain text above the `---` line.

Staff open the email with the envelope icon beside the post's date. If you are staff, ask for another patch rather than applying it from there: the same thing that kept the patch from being offered can make `git am` misread the email.

| Reason | What causes it | What the sender does |
| - | - | - |
| Git doesn't read one patch in it | The email is malformed, or it has several emails in it, or its message isn't in the character set that it declares, or Git doesn't know that set. | Send each commit with [`git send-email`](send-patches.md). |
| Git reads no email address for its author in it | The author has no address. | For your commit, set `git config user.email`, then run `git commit --amend --reset-author --no-edit`. For someone else's, run `git commit --amend --no-edit --author='Ada Example <ada@example.com>'`, with their name and address. |
| its message, subject, date, or author has characters that a terminal can't show safely | There is a control character in it, such as an escape. | Run `git commit --amend`, and remove the character. |
| its message, subject, date, or author isn't all UTF-8 | The email has bytes there that aren't text in the character set that it declares, or a file that isn't text is attached before the patch. | Run `git commit --amend`, and save the message in UTF-8. Attach nothing. |
| Git reads something else in a patch file of it | The email has a form that the plugin can't write a patch file for. | Send the commit with [`git send-email`](send-patches.md), with nothing else in the email. |
| it is larger than 10 MB | The patch, with its author and message, is too large for Discourse to keep. | Split the commit into several. |
| Git isn't working on the forum's server | Git is missing or fails there, or takes longer than 20 seconds to read the email. | Nothing, at first. The forum's admin [has Git fixed](#when-git-isnt-working). |

### When Git isn't working

If you are the forum's admin, look in the forum's log, at `/logs`, for an error with the message "Failed to read an email as a patch". In the forum's container, `git --version` has to work for the user that Discourse runs as, and print 2.47 or later. Once Git works, people can send these patches again.

When one email has this reason and others don't, Git most likely took too long to read that email.

## A post with no diff and no reason

The plugin took the email for no patch, so Discourse made an ordinary post of it. Staff can find the cause in the original email:

| Cause | What the sender does |
| - | - |
| The diff is in an attachment, or only in HTML. | Send it with [`git send-email`](send-patches.md). |
| The email has no `---` line, no diffstat, or no line that starts with `diff --git`. | Send it with `git send-email`, with no `-p` or `--no-stat`. |
| The email was forwarded. | [Send the commit](send-patches.md#send-someone-elses-commit) with `git send-email`. |
| The email arrived while the plugin was off or not installed, or while it was failing. | Send it again. |

When an email makes no post at all, Discourse refused it, or it waits for review. Admins find the reason under "Email logs" in the admin pages, in the "Rejected" log, and find waiting posts in the review queue.
