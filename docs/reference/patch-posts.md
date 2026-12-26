# Patch posts

A patch post is what Discourse makes of a [patch email](patch-emails.md). It's a topic, or an answer in one, [as Discourse decides](discourse-and-email.md#a-topic-or-an-answer). A patch sent to the address of a group is a private message, and only the people in it can open its file.

## What is in the post

From top to bottom:

| Part | What it has |
| - | - |
| Title of the topic | The subject as it was sent, `[PATCH]` included, up to 255 characters |
| Name on the post | The account of the email's sender, who may not be the author |
| Text | The commit message in a code block: the summary, an empty line, and the rest |
| Author line | `Author:` and the author's name, never the address. A post doesn't have it when the author didn't give a name. |
| Diff | Everything below the `---` line, in a code block: notes, the list of changed files, the diff, and any signature |
| Note | A link to the [patch file](patch-files.md), and the command that applies it |

For example:

~~~text
Greet everyone

A greeting is for each person in the room.

Author: Ada Example

 greeting.txt | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/greeting.txt b/greeting.txt
index e965047..991915b 100644
--- a/greeting.txt
+++ b/greeting.txt
@@ -1 +1 @@
-Hello
+Hello, everyone

Patch file: curl -fsSL https://forum.example.com/git-patches/42.patch | git am
~~~

Only the text is the post's to edit. The rest comes from the saved patch, each time Discourse makes the page of the post.

## Where the page differs from the patch

The patch file has none of these changes.

| In the patch | On the page |
| - | - |
| A diff of more than 150,000 characters | The list of changed files, and "This diff is too long to show here." If the list is as long, only the sentence. |
| A control character, such as an escape | A symbol, such as `␛` or `<U+0085>`. In the message, `�`. |
| Bytes that aren't UTF-8 | `�` |
| A carriage return at the end of a line of a file | Nothing |
| A character that changes the direction of text | Discourse's mark for it, such as `<U+202E>` |
| The bytes of an attached file that isn't text | Nothing |
| A message that is shorter or longer than a post may be | "This patch was sent by email.", under the message if it's short, and in its place if it's long |

The code block counts toward the length of the message, which is from 20 to 32,000 characters with Discourse's default settings.

## When the patch isn't offered

The post has the text above the `---` line, and a sentence that says [why the patch can't be offered](messages.md#reasons-that-a-patch-isnt-offered). It has no diff and no file. The plugin keeps the reason, and nothing of the patch.

## What happens to the patch later

| Event | The patch |
| - | - |
| Someone edits the post | Stays as it arrived |
| A moderator moves the post, or an admin gives it another owner | Goes along. When Discourse makes a new post for the move, the file has a new address. |
| The author of the post deletes it | Is off the page, and its file is gone. Both are back if the author undoes that. |
| Staff delete or hide the post | Its file is gone for everyone who can't see the post. Of a deleted post, it's gone for staff as well, though they still see the diff. |
| An approver lets a waiting post through | Is there as if the post had never waited |
| An admin anonymizes the account that wrote and sent it | Has the account's new name and address as its author |
| The email is erased | Stays |

## Known limits

- The plugin doesn't check that a patch applies to anything. It doesn't have your project's files.
- It finds patches in the plain text of an email alone. [Patch emails](patch-emails.md#what-the-plugin-leaves-to-discourse) lists what it passes over.
- It doesn't offer a patch that is larger than 10 MB, or that Discourse may have changed on arrival. [Messages](messages.md#reasons-that-a-patch-isnt-offered) has every reason.
- There is no file of a whole series.
- After an admin merges two accounts, anonymizing the one that is left doesn't change the authors of patches that the other one sent.

## Where else the patch appears

- Search finds a post by the text of its diff.
- The HTML version of an email that Discourse sends about the post has the diff. The plain-text version has the message alone.
- The review queue shows the message, and not the diff.
- Watched words apply to the message, and not to the diff or the author's name.
