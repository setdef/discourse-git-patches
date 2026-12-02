# What a patch's post shows

This page describes the post that a patch makes, for anyone who sends, reads, or applies patches or runs the forum.

## Which emails become patches

The plugin looks at every email that Discourse makes a post from: one to a category, one to a group, and one that replies to a post. It finds a patch in an email whose plain text has, in order:

1. a `---` line, alone on its line
2. a diffstat, with a line such as ` greeting.rb | 4 ++--` or ` logo.png | Bin 0 -> 68 bytes`
3. a line that starts with `diff --git`

That is what [`git format-patch`](https://git-scm.com/docs/git-format-patch) writes and `git send-email` sends.

Git then reads the email on the forum's server, as [`git am`](https://git-scm.com/docs/git-am) reads it on yours. When an email has an HTML version or attachments too, Git reads those as text:

- before the patch, they are in the commit message
- after the patch, they are below the diff, and `git am` ignores them

`git am` of the patch file makes the same commit as `git am` of the email: author, date, message, and changes. A patch for which that isn't so [isn't offered](patches-not-offered.md).

The plugin leaves every other email to Discourse, such as a cover letter, which has no diff, and a reply that quotes a patch with `>`. It also leaves these, even with a patch in them:

- an email that someone forwards
- an email that has a key from one of the forum's notifications in it, such as the one in an unsubscribe link, because anyone could use a published key

Discourse decides who may send email to the forum.

## The parts of the post

| Part | Where it comes from |
| - | - |
| Title | The email's subject, when the email starts a topic |
| Text | The commit message, in a code block. The forum makes no link, mention, or formatting of anything in it. |
| Author line | The author's name. Their address isn't in it. An author with no name that Git would record has no line. |
| Diff | The text after the `---` line: any notes, the diffstat, and the diff. When a line of the message starts with `diff -`, with `Index: `, or with `--- ` and a name, Git applies what it can from there on, so the diff starts at that line, and the message ends before it. To keep such a line in a message, indent it. |
| "Patch file" and the command | A link to the patch as a file, and the command that applies it. They are there while `git patches serve files` is on. |

When a message is too short or too long for a post on that forum, the text has the sentence "This patch was sent by email." after it or in its place.

The author is the one that `git am` credits: the one in the `From:` line at the top of the email's body, or, when there is none, in the email's From header. The post's account is the sender's, whoever the author is.

The text is an ordinary post's text, which people edit as they do any other. The author line, the diff, and the command aren't in it, so they aren't in the editor, and no edit changes them.

### What the diff shows in place of some characters

A page can't show every character that a file can have:

- a control character, such as an escape, is shown as a symbol, such as `␛`
- a character that changes the direction of text is shown as a code, such as `<U+202E>`
- a carriage return at the end of a line isn't shown
- "�" is shown for bytes that aren't UTF-8, such as those of a letter in Latin-1
- an attached file that isn't text, such as an image, isn't shown where it follows the last line that Git applies

The patch file has the characters as they were sent.

### A diff too long to show

A page shows diffs of up to 150,000 characters. In place of a longer one, it shows the diffstat and the sentence "This diff is too long to show here." If the diffstat is longer than that too, only the sentence is there. The patch file has the whole diff. Discourse's `max post length` limits only the post's text.

## The patch file

The file is at `/git-patches/` on the forum, under the number of the post in Discourse's database, as in `https://forum.example.com/git-patches/42.patch`. It is in the form that `git format-patch` writes, with the author's name and address, the date, the subject, the message, and the diff. No other header of the email is in it. `git am` makes one commit of the file.

A file with carriage returns, NULs, or bytes that aren't UTF-8 is all in ASCII, in the encoding that email calls quoted-printable, and `git am` decodes it. Any other file is text that you can read.

Anyone who can see the post can open the file, and nobody else can. A file that you can't open answers with error 404, as does one that isn't there. While a post is deleted, nobody can open its file. While it is hidden, only people who can see hidden posts can.

## What happens to the patch later

| If someone | The patch |
| - | - |
| Edits the post | Doesn't change |
| Moves the post to another topic | Goes with it. The first post of a topic is copied, and the copy has a file at another address. |
| Gives the post another owner | Doesn't change, and keeps its author |
| Hides or deletes the post | Goes with it, and comes back with it |
| Anonymizes the sender's account | May have [its author replaced](take-down.md#anonymized-accounts) |
| Turns off `git patches enabled` | Isn't served until it is on again. Discourse stops showing it when it cooks the post again. |

## Known limits

- **The plugin doesn't check that a patch applies.** It doesn't have your project's files.
- **Patches in attachments, in HTML alone, and in forwarded email aren't found.**
- **Some patches are found and not offered**, such as one larger than 10 MB, or one that Discourse may have changed on arrival. [When a patch isn't offered](patches-not-offered.md) has each reason.
- **There is no file of a whole series.** Readers apply its patches one at a time.
- **The file has no `Message-ID`**, so `git am --message-id` adds nothing to the commit.
- **In the emails that Discourse sends about a post**, the HTML version has the diff, and the plain-text version doesn't.
- **Discourse's watched words work on the message**, and not on the diff or on the author's name.
- **A reply can be taken for a patch.** When someone answers a patch with all of it under their words and no `>` before its lines, the email has a patch in it, and the plugin credits it to them.
- **After you merge two accounts**, anonymizing the one that is left doesn't change the authors of patches that the other one sent.
