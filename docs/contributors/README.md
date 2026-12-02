# Contributor documentation

You have read the code, its specs, and its doc comments, and something still looks odd, or you know a better way. This page is for that moment. The rules for making a change are in [CONTRIBUTING.md](../../CONTRIBUTING.md).

## A page that can differ from its file

The plugin goes to great lengths to make a patch file exact, and then shows a page that leaves out long diffs, swaps control characters for symbols, and has text above it that anyone with an edit button can change. That looks like guarding the wrong door.

It's because of how people review. They run the command, and read the commit in their clone with the Git viewer they like. Nothing from the patch has run, nobody else has seen it, and dropping it takes one command. The page only has to help them decide whether that's worth doing. So a fault in the page wastes someone's time, and a fault in the file gives them a commit that nobody sent.

## A patch stored twice

Discourse already keeps the email, and the plugin keeps the patch again beside the post. Reading the email on demand would need no second copy, and would let a fixed reader correct old patches. But Discourse erases the email when an admin anonymizes an account, and a reader that runs for every visitor lets a stranger decide how much work each visit costs.

An upload is the obvious home for an attachment. The post's text has to link to it, so an editor can remove the link, and by default Discourse serves uploads without asking who can see the post.

The patch could also be ordinary text in the post, which is simplest, and survives the plugin's removal. Then whoever can edit the post can change what somebody else sent, Discourse tidies its spaces, and the limit on the length of a post becomes a limit on patches.

## Changes kept in two forms

A saved patch has its changes as text, or in Base64 when they aren't text. Base64 for all of them would be one form, and simpler.

Most patches are UTF-8, and Base64 makes them a third larger, under Discourse's limit on what a post keeps. An admin who looks for an address in the database also finds it in text. Bytes have to be in another form all the same: what a post keeps is JSON, which has no bytes, and Postgres reads no JSON with a NUL in it. The two forms have different names, so a text that looks like Base64 is still a text.

## HTML from the server

A Discourse developer would reach for a serializer and a component in the app. The diff would then be missing from notification emails, from search, and for anyone without JavaScript. Discourse makes all of those from the cooked HTML, so the patch goes there.

## A private method of Discourse's

Prepending to `Email::Receiver` and overriding a private method is what a plugin shouldn't do. Between taking an email and making a post of it, the receiver applies no modifier, and triggers no event but one for bounces. The other public way in is to turn off `trim incoming emails`, which changes every email on the forum.

Saving the patch looks easier, because two events seem made for it. `before_create_post` fires only for a post that Discourse validates, and Discourse validates none from someone with no account, which is how many patches come. `post_created` fires after Discourse has queued the job that cooks the post again. A spec that uses an ordinary account passes with either.

## Two programs for each patch, twice

Ruby has a mail parser, and the plugin already uses it. Running `git mailsplit` and `git mailinfo` for a patch, and again for the file that the forum would serve, looks like a slow way to read what is in memory.

It's because a commit that nobody sent is the worst thing that the plugin can make, and the differences between mail parsers are where it would come from. `git am` takes the last of two headers, reads an HTML part as text, and drops parentheses from a name. A parser that agrees about all of that is a copy of Git's, which has to be kept up with it. Having Git read the file as well turns every fault of the plugin's into a patch that isn't offered.

## Git as it is, without a library for Git

Libraries that read repositories don't read email, and `git am` would need a repository and would write a stranger's files in it.

Discourse has a class that runs programs in a sandbox, and the plugin goes past it to the library that it uses. Discourse's class can't give a program a file to read, and `git mailinfo` reads nothing else. Where a system has no sandbox, it runs the program with no limit on what the program writes. The plugin then runs the program itself.

## A whole email for Git

Git gets the HTML, the attachments, and the mailing list's footer, and they end up in the patch. Giving Git the one part that has the patch would make a better page. It would also make another commit than `git am` makes of the email, and people who compare the two can't tell which of them to believe.

## A look at the email before Git gets it

The plugin looks for a patch with its patterns, and then asks Git, which would know. It looks first because most email has no patch, and starting a program for each is waste. It also needs an answer when Git has none: a patch that Git can't read gets a post with a reason, and any other email goes to Discourse.

## A post for a patch that nobody can apply

When the plugin can't offer a patch, it could leave the email to Discourse and do no harm. But Discourse cuts an email at its first `---` line, which in a patch comes before the diff, and refuses an email with nothing above that line. A commit with only a subject is such an email. Its sender is told that it was empty, and the forum is told nothing. A post with a reason on it tells both, and because there is a post, Discourse keeps the whole email for staff.

## No way to redact a patch

People paste passwords, and an admin will ask to remove one line. A patch with a line removed would look like one that was sent that way, with the sender's name on it. Deleting the post is the only way, and the sender can send another.

## A narrow idea of a patch

`git am` takes patches with no diffstat, in attachments, and in forms that `git format-patch` never writes. An email with a diff in it can also be people talking about one, and offering a review as somebody's commit is worse than leaving a patch to Discourse. A diffstat between a `---` line and a `diff --git` line is the cheapest sign that a program wrote the email.

## Questions and corrections

Ask in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches), or say there that this page is wrong.
