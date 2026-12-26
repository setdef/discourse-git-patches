# About sending patches to a forum

A patch is a commit that travels by itself. `git format-patch` writes one as text: who made the change, why, and what it changes. `git am`, on another computer, reads the text and makes the commit again, with the same author and the same message. Between the two, the patch can go by any road that carries text, and Git was made for a project whose road was email.

## Why anyone still does this

To send a change through a site such as GitHub, a contributor needs an account there, a copy of the project there, and a branch in that copy. To send a patch, they need an email address. For a one-line repair to a project that they'll never visit again, that is a real difference. It's also one for people who won't or can't have an account with the company that runs the site.

Email asks something in return. The contributor has to set up Git to send it, once, which is more work than most people expect. Those who do it have often thought about the change as well.

The traditional other end is a mailing list, where patches land among everything else, and each reader keeps track of them in a mail program. A forum gives the same patch an address that people can link to, a page that anyone can read without subscribing, a search, and moderators. People who like email keep using it. People who don't can answer in a browser.

## What a forum does to a patch without help

Discourse takes email, but it expects letters. In a letter, whatever comes after a line of hyphens is a signature, and it's kind to readers to hide it. In a patch, the line `---` comes after the message, and the diff comes after the line. So Discourse posts the message and cuts off the change. If the commit has only a summary, nothing is above the line, and Discourse tells its sender that the email was empty.

What is left of a patch would then be read as Markdown. Asterisks in a message would turn into emphasis, and a name with an `@` before it would notify somebody.

discourse-git-patches steps in between. It recognizes a patch, keeps all of it, and has Discourse show the message as the author typed it, the diff under it, and a command that applies it. It leaves every other email to Discourse, cover letters and answers among them.

## Why it's strict about what a patch is

`git am` takes patches in more forms than the plugin does, such as attached files and diffs with no list of changed files. The plugin looks for the one form that `git send-email` writes, because an email with a diff in it can also be two people talking about one. Offering a reviewer's suggestion as somebody's commit is worse than leaving a real patch to Discourse, whose author can send it again.

## Why each patch is a topic

A series of patches is a conversation in parts, and on a mailing list it's one thread. On a forum it usually becomes several topics, and that follows from how Discourse guards its answers. Whoever could answer by email with nothing but a header could also answer in a member's name. So Discourse gives each member a secret address to answer to, and doesn't believe an email that comes without one. Git can't know that address. A category that mirrors a mailing list gives up the guard, and gets its threads back.

There's something to be said for the topics. Each patch can be reviewed, applied, and closed by itself, which is how a good series is built anyway.
