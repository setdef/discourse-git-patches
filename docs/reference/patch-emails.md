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
- The plugin reads an email once, when it arrives. It never reads it again for a page or a file.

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

## Limits

| Limit | Value | Past it |
| - | - | - |
| Size of a patch that is offered | 10 MB as the plugin stores it. A patch that isn't UTF-8 takes a third more there. | The post says that the patch is larger than 10 MB. |
| Size of an email that is read | 32 MiB | The same |
| Time to read an email | 20 seconds | The post says that Git isn't working. |
| Keys looked for in one email | 500,000 places where one could start | The email is left to Discourse. |

Reading an ordinary patch takes less than a second. One of 9 MB takes less than 15.
