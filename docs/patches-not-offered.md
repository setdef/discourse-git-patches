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
| Discourse may have changed characters in it on arrival, which `git send-email --transfer-encoding=quoted-printable` prevents | The email has unencoded characters beyond ASCII, such as the "ë" in a name, and [Discourse may have converted them from another character set](#characters-that-discourse-may-have-changed). | Send it again with `git send-email --transfer-encoding=quoted-printable -v2 -1`. |
| Git reads something else in a patch file of it | The email has a form that the plugin can't write a patch file for. | Send the commit with [`git send-email`](send-patches.md), with nothing else in the email. |
| it is larger than 10 MB | The patch, with its author and message, is too large for Discourse to keep. | Split the commit into several. |
| Git isn't working on the forum's server | Git is missing or fails there, or takes longer than 20 seconds to read the email. | Nothing, at first. The forum's admin [has Git fixed](#when-git-isnt-working). |

### Characters that Discourse may have changed

When an email isn't all UTF-8, Discourse makes UTF-8 of it, and leaves no sign that it did. It does that before it keeps any email, and, with direct delivery, before it queues the email. Unless its sender says otherwise, `git send-email` labels a patch to a Latin-1 file as UTF-8, so once Discourse has converted that patch, it looks like a patch to a UTF-8 file. `git am` would make a commit of it that nobody sent.

The plugin offers no patch that could be one of these:

| How the email came | Is it offered with such characters in it? |
| - | - |
| Over POP3 | Yes. Discourse hands over the email as it was sent. |
| By direct delivery | Yes, with the bytes that were sent, when the plugin [remembers how the email arrived](#what-the-plugin-remembers-of-email). It doesn't when it was off then, when Discourse got to the email only after three days or 10,000 others like it, or when the mail receiver posts the email in the deprecated `email` parameter of Discourse's API. Nor is a patch offered when two emails arrived that Discourse makes the same text of. |
| It is the stored email of an [earlier post](earlier-posts.md) | No |

Only email in which every character beyond ASCII is in Latin-1 or Windows-1252 is affected. They have the letters of Western European languages, dashes such as "—", curly quotation marks, and "€". An email that also has a character such as "ż", "茶", or an emoji can't come from such a conversion.

If you are the sender, have Git encode your email in plain ASCII from now on, which arrives as you sent it. In your clone:

```sh
git config sendemail.transferEncoding quoted-printable
```

`base64` works as well. Then send the patch again.

### What the plugin remembers of email

This section is for the forum's admins. With direct delivery, while `git patches enabled` is on, the plugin remembers how each email arrived that Discourse converts, or could have made of another. It keeps none of the email:

- **What:** a SHA-256 digest of the email as Discourse queues it, the word `unchanged` or `converted`, and the time. Nobody can get the email from a digest. Somebody who has the same email can tell that it arrived.
- **Where:** in the forum's Redis, beside Discourse's queue, which has the whole email. It is in no backup of the forum.
- **How long:** until the next such email comes after three days, and for six days at most, or for less time when 10,000 others come after it.
- **Who can read it:** whoever can read the forum's Redis, such as someone who can enter the forum's container. No page of the forum shows it.

### When Git isn't working

If you are the forum's admin, look in the forum's log, at `/logs`, for an error with the message "Failed to read an email as a patch". In the forum's container, `git --version` has to work for the user that Discourse runs as, and print 2.47 or later. Once Git works, the task in [Save the patches of earlier posts](earlier-posts.md) gives these posts their patches, but for those with [characters that Discourse may have changed](#characters-that-discourse-may-have-changed). People can also send them again.

When one email has this reason and others don't, Git most likely took too long to read that email.

### Send a file as binary

Git can send the changes to a file as encoded data, in plain ASCII letters. Readers then see that the file changed, and can't see how. For a file called `menu.txt`:

1. Tell Git to treat the file as binary in your clone:

   ```sh
   echo 'menu.txt -diff' >> .git/info/attributes
   ```

2. Send the commit again:

   ```sh
   git send-email -v2 -1
   ```

`git am` makes the same change to the file that your commit did. Git shows you no diff of that file either, until you remove the line from `.git/info/attributes`.

## A post with no diff and no reason

The plugin took the email for no patch, so Discourse made an ordinary post of it. Staff can find the cause in the original email:

| Cause | What the sender does |
| - | - |
| The diff is in an attachment, or only in HTML. | Send it with [`git send-email`](send-patches.md). |
| The email has no `---` line, no diffstat, or no line that starts with `diff --git`. | Send it with `git send-email`, with no `-p` or `--no-stat`. |
| The email was forwarded. | [Send the commit](send-patches.md#send-someone-elses-commit) with `git send-email`. |
| The email quotes an email from the forum, with a secret key in it. | Send the patch in an email with no quotation. |
| The patch has more than 500,000 places where such a key could start, in runs of hexadecimal digits, which is too many to look up. | Split the commit, or [send the file as binary](#send-a-file-as-binary). |
| The email arrived while the plugin was off or not installed, or while it was failing. | Nothing. An admin can [save the patches of earlier posts](earlier-posts.md). |

When an email makes no post at all, Discourse refused it, or it waits for review. Admins find the reason under "Email logs" in the admin pages, in the "Rejected" log, and find waiting posts in the review queue.
