# About the patch file and its commit

Under a patch, a forum shows a link and a command. The plugin promises something exact about them: `git am` of the file makes the commit that `git am` of the email would make. This page is about what that promise costs, and what it doesn't cover.

## The page is a picture, and the file is the patch

The page is there to help you decide whether a patch is worth trying. For that, it may leave things out. It shows the list of files in place of an enormous diff, and a symbol in place of a character that a browser can't draw. The text above the diff is an ordinary post, and people can edit it.

The file isn't made from the page. The plugin saved the patch when it arrived, apart from the post, and nobody can edit it: neither the sender, nor a moderator, nor an admin. So review the commit. Applying a patch runs nothing in it, and until you push, the commit is on your computer alone. `git show` shows it all, in the viewer that you trust, and dropping it takes one command.

There's one place where this matters more than elsewhere. A character that reverses the direction of text can make code look like other code. Discourse marks such characters on the page, and your viewer may not.

## Why Git reads every patch twice

Email is older than Git, and stranger than it looks. A header can come twice, a name can be written in three ways, and a mailing list can add a footer. `git am` has an answer to each of these, and other programs that read email have other answers. A plugin that read patches in its own way would now and then make a commit that nobody sent: with another author, or with a line of the message missing.

So the plugin doesn't trust itself. It has the forum's Git read the email, writes the file, and has Git read the file. If Git doesn't read the same in both, there is no file. The post says so, and gives a reason.

You can also see from this why odd things stay. If a mailing list put a footer under the diff, it's in the file and on the page, because it's in the email. `git am` steps over it, as it would in the email.

## Why a refusal is better than a guess

A patch that can't be offered costs its author a second email. A commit that differs from what its author sent costs more: somebody has to notice, and the name on it is the author's. When the plugin can't be sure, it refuses.

A control character in a message is a different case. Git reads those without trouble. But some terminals obey them, and `git am` prints the summary in yours. A summary could hide a line, or rewrite one that is already on your screen. The plugin refuses those for your sake and not for Git's.

## Letters that change on the way

The hardest refusal to make sense of is about a letter such as "ë". It starts in Git. When a changed file isn't in UTF-8, `git send-email` labels the email as UTF-8 all the same, unless its sender says otherwise.

Then Discourse gets the email. When the bytes aren't valid UTF-8, it takes them for ISO-8859-1, an older way to write Western European letters, and turns them into UTF-8. For a letter to the forum, that's a kindness. For a patch, it changes the file that the patch changes. And nothing shows that it happened. An email in UTF-8 and one that Discourse has converted can be the same, byte for byte.

So the plugin has to know what came in the door. With POP3 polling, the plugin gets the bytes themselves. With direct delivery, it looks at each email before Discourse does, and remembers which of the two kinds it was. If it can't know, because it was off or because the email came too long ago, it refuses.

`--transfer-encoding=quoted-printable` avoids all of this. It writes every such letter in plain ASCII, as `=C3=AB`, and nothing on the way has a reason to touch it. The people who read the patch see "ë" either way.
