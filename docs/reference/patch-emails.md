# Patch emails

A patch email is one that has a patch in the form that `git format-patch` writes, such as `git send-email` sends. The plugin looks at each email that Discourse makes a post of, while `git_patches_enabled` is on: one to a category, one to a group, and one that answers a post.

## What makes an email a patch

The plain text of the email has all of these, in this order, each at the start of a line:

1. a line with `---` and nothing after it but spaces or tabs
2. a line of the list of changed files, such as ` greeting.txt | 2 +-` or ` logo.png | Bin 0 -> 512 bytes`
3. a line that starts with `diff --git `

There can be other text between them. The subject doesn't matter: `[PATCH]` in it is a habit, and not a condition.

The plain text of an email with several parts is its first part of the type `text/plain`. An email with HTML alone has none.

## What the plugin leaves to Discourse

Discourse trims these and posts them like any other email, or refuses them:

| Email | Why it isn't taken for a patch |
| - | - |
| A cover letter | It has no diff. |
| An answer that quotes a patch | The lines start with `> `. |
| A patch attached to an email, or sent with `--attach` or `--inline` | The diff isn't in the plain text. |
| A patch made with `--no-stat` | It has no list of changed files. |
| A forwarded email, whose subject starts with `Fwd:`, `Fw:`, or `Tr:` | The person who forwards it isn't its sender. Discourse's setting `forwarded_emails_behaviour` applies. |
| An email that quotes the unsubscribe link or the reply address of an email from the forum | Those have keys that only their reader may have, and Discourse trims them away. |
| A report that an email couldn't be delivered | Discourse handles those itself. |

An answer that has a whole patch in it with no `>` before its lines is taken for a patch, and the plugin credits it to the person who answers.

## How the email is read

- Git reads the whole email with the programs that `git am` uses, `git mailsplit` and `git mailinfo`, so the commit is the one that `git am` makes of the email.
- Every part of the email counts. The text of an HTML version or of an attached file ends up in the commit message when it comes before the diff, and below the diff when it comes after. `git am` ignores what is below.
- The message ends at the first line that Git takes for the start of a patch: one that is only `---`, or that starts with `diff -`, with `Index: `, or with `--- ` and a name. A line that is indented isn't one.
- `Re:` and what is in square brackets at the start of the subject aren't in the commit's summary.
- `From:`, `Date:`, and `Subject:` lines at the top of the text take the place of those in the email's headers, as `git send-email` writes them for a commit by someone else.
- The plugin reads an email when Discourse receives it: once, and again after each time that the patch [waits](#patches-that-wait). It never reads the email for a page or a file.

## Emails that aren't in ASCII

Discourse converts an email whose bytes aren't UTF-8 before anyone else sees it. A letter such as "ë" can then be in other bytes than its author sent.

This touches only an email in which every character outside ASCII is one of ISO-8859-1 or Windows-1252. Those have the letters of Western European languages, dashes such as "—", curly quotation marks, and "€". An email that also has a character such as "ż", "茶", or an emoji can't come from such a conversion, so its patch is offered however it came. For the others, that depends on how the email came:

| The email came | The patch is offered |
| - | - |
| All in ASCII, as with `--transfer-encoding=quoted-printable` | Always |
| Over POP3 polling | Always |
| By direct delivery, as from Discourse's mail receiver | When the plugin remembers how it arrived |
| In another way: in the deprecated parameter `email` of Discourse's API, or as the kept email of an earlier post | Never |

For direct delivery, the plugin remembers the newest 10,000 emails that Discourse converted or could have made of another. It remembers each for three days at least and six at most, as [a digest, and nothing that the email says](../explanation/privacy.md#what-the-plugin-remembers-of-email). It doesn't remember emails that came while `git_patches_enabled` was off. When Discourse makes the same text of two emails, neither is offered.

## Patches that wait

By [its settings](settings.md#settings-of-discourse-that-matter-to-patches), Discourse limits how often a member who isn't on the staff can start a topic: by default, every 15 seconds, and 20 times in a day. A patch that comes too soon waits. The plugin keeps its email, and has Discourse receive it again when the limit is over. That is so however the email came, and for Discourse's limits on answers too.

| | A patch that waits |
| - | - |
| Turn | The patches of one member are posted in the order in which they were sent, by the dates of the emails. `git send-email` dates the patches of a series in the order of their numbers. A patch that arrives when others wait goes in the same line. When none waits yet and the forum works on several at the same moment, any one of them can be posted first. |
| Longest wait | 50 minutes. When a limit lasts longer than that, the patch is refused at once, and its sender has [an email](messages.md#in-an-email-to-the-sender) that says why. |
| For its sender | Nothing to do. The topic is there when its turn has come. With Discourse's default settings, a series of 20 patches takes five minutes or more. |
| In **Admin > Email logs** | On the **Received** tab, and its subject there isn't a link, because it has no post. It isn't on the **Rejected** tab. A patch that was refused is, with the error `RateLimiter::LimitExceeded` and the text of the email to its sender. |
| The post and the patch file | The same as if the patch hadn't waited |
| A second copy of the email | Ignored, as Discourse ignores one after there is a post |
| When the forum restarts or is upgraded | It goes on waiting. When the forum was down for longer than the longest wait, Discourse takes one of the member's patches, and those that the limit still holds back are refused. |
| When `git_patches_enabled` is turned off | It goes on waiting. Discourse then posts it as ordinary email. |
| When the sender's account is anonymized or deleted | The email is deleted, and there is no post. |
| When the plugin is removed | It's lost. [Remove the plugin](../how-to/turn-off.md#remove-the-plugin) an hour after the last patch came. |

A patch doesn't wait for an earlier one of its series that hasn't arrived. Topics that the member writes on the site count toward the same limits. Staff and people with no account have no such limits, so their patches never wait.

Only patches wait. A cover letter is ordinary email, and Discourse [drops](discourse-and-email.md#emails-that-discourse-drops-without-an-answer) one that comes too soon.

## Patches with the same message

Discourse refuses a member's post when it has the text of one that they posted in the last five minutes. An admin can choose another time in `unique_posts_mins`. The text of a patch post is the commit message, and for a patch, the changes count as well:

| A member's patch has | Discourse |
| - | - |
| The message of another, other changes, and another subject, such as a second version sent with `-v2`, or patch 2 of a series in which each is called "Fix a few typos" | Posts it |
| The message of another, other changes, and the same subject | Refuses it, however long ago the other came, because two topics can't have one title. Send a second version with `-v2`. Give separate patches different summaries, or send them as a series, whose subjects Git numbers. A patch that becomes an answer in a topic is posted. |
| The message and the changes of one that they posted in that time | Refuses it, with [an answer](discourse-and-email.md#emails-that-discourse-refuses) that says "too similar to what you recently posted" |

The changes are all that is below the `---` line, so a patch with another note there is posted. The author, the date, and the subject's `[PATCH]` don't count.

Of a patch that [isn't offered](messages.md#reasons-that-a-patch-isnt-offered), the plugin keeps the reason alone, so the reason counts in place of the changes. Discourse posts such a patch again as soon as its sender has put it right. It refuses another with the same message that can't be offered for the same reason.

Where posts wait for a moderator, a patch that is sent twice can wait twice. Discourse doesn't compare texts at all for staff and people with no account, in a category that mirrors a mailing list, or for a new message to a group.

## Limits

| Limit | Value | Past it |
| - | - | - |
| Size of a patch that is offered | 10 MB as the plugin stores it. A patch that isn't UTF-8 takes a third more there. | The post says that the patch is larger than 10 MB. |
| Size of an email that is read | 32 MiB | The same |
| Time to read an email | 20 seconds | The post says that Git isn't working. |
| Keys looked for in one email | 500,000 places where one could start | The email is left to Discourse. |

Reading an ordinary patch takes less than a second. One of 9 MB takes less than 15.
