# Contributor documentation

You have read the code, its specs, and its doc comments, and something still looks odd, or you know a better way. This page is for that moment. The rules for making a change are in [CONTRIBUTING.md](../../CONTRIBUTING.md).

## A private method of Discourse's

Prepending to `Email::Receiver` and overriding a private method is what a plugin shouldn't do. Between taking an email and making a post of it, the receiver applies no modifier, and triggers no event but one for bounces. The other public way in is to turn off `trim incoming emails`, which changes every email on the forum.

## Two programs for each patch, twice

Ruby has a mail parser, and the plugin already uses it. Running `git mailsplit` and `git mailinfo` for a patch, and again for the file that the forum would serve, looks like a slow way to read what is in memory.

It's because a commit that nobody sent is the worst thing that the plugin can make, and the differences between mail parsers are where it would come from. `git am` takes the last of two headers, reads an HTML part as text, and drops parentheses from a name. A parser that agrees about all of that is a copy of Git's, which has to be kept up with it. Having Git read the file as well turns every fault of the plugin's into a patch that isn't offered.

## Git as it is, without a library for Git

Libraries that read repositories don't read email, and `git am` would need a repository and would write a stranger's files in it.

Discourse has a class that runs programs in a sandbox, and the plugin goes past it to the library that it uses. Discourse's class can't give a program a file to read, and `git mailinfo` reads nothing else. Where a system has no sandbox, it runs the program with no limit on what the program writes. The plugin then runs the program itself.

## A whole email for Git

Git gets the HTML, the attachments, and the mailing list's footer, and they end up in the patch. Giving Git the one part that has the patch would make a better page. It would also make another commit than `git am` makes of the email, and people who compare the two can't tell which of them to believe.

## A look at the email before Git gets it

The plugin looks for a patch with its patterns, and then asks Git, which would know. It looks first because most email has no patch, and starting a program for each is waste.

## A narrow idea of a patch

`git am` takes patches with no diffstat, in attachments, and in forms that `git format-patch` never writes. An email with a diff in it can also be people talking about one, and offering a review as somebody's commit is worse than leaving a patch to Discourse. A diffstat between a `---` line and a `diff --git` line is the cheapest sign that a program wrote the email.

## Questions and corrections

Ask in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches), or say there that this page is wrong.
