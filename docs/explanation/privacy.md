# About what the plugin keeps, and who can see it

A patch says who wrote it. That's part of its worth: the commit has the author's name and address, and keeps them for as long as the project's history lasts. On a forum, the same facts are on a public page. This page is about where they go.

## The page has the name, and the file has the address

Under a patch, the page shows the author's name. It never shows the address, because pages are what search engines and address collectors read.

The patch file has the address, since `git am` needs it to make the commit. Anyone who can see the post can open the file. In a public category, that is everyone. This is no more than a public mailing list or a public repository does, but people who send a patch to a forum may not expect it, so it's worth telling them before they send. A forum that can't publish addresses can stop serving the files, and still show the diffs.

The message is a third place. Many projects ask for a line such as `Signed-off-by: Ada Example <ada@example.com>` in it. The author wrote that for people to read, and the page shows it.

## The patch is kept apart from the post and the email

The plugin saves the patch with the post, in a place of its own. That has three effects that you might not guess:

- Editing the post doesn't change the patch, so an edit can't take a secret out of it.
- The patch stays when Discourse erases the email.
- The patch goes where the post goes. In a private category, the file is as private as the post.

There's no way to remove one line from a patch, and that is on purpose. A patch with a line missing would look like one that was sent that way, with the sender's name on it. Someone can delete the post, and the sender can send another.

## What anonymizing does

When an admin anonymizes an account, Discourse replaces who the account is and leaves what its owner wrote. The plugin does the same. In each patch that the person both wrote and sent, it puts the account's new name and address in place of the old ones, in the page and in the file.

It leaves names in the text of a message or a diff, as Discourse leaves them in the text of a post. And it can't tell who a patch is about when somebody else sent it: the account that Discourse knows is the sender's.

## What the plugin remembers of email

For an email that comes by direct delivery and isn't all in ASCII, the plugin has to know later [how it arrived](files-and-commits.md#letters-that-change-on-the-way). Keeping the email would put people's letters in one more place. The plugin keeps a short code in place of it, a SHA-256 digest made from the whole email, from which nobody can get the email back. Someone who has the same email could tell that it arrived, and nothing more. With the digest, the plugin notes how the email came, and when. It does this for every such email, patch or not, since it can't yet tell them apart.

The digests are in the forum's Redis, beside the queue where Discourse itself keeps each whole email until it's posted. They're on no page of the forum and in no backup. The plugin forgets each within six days, or sooner when 10,000 others have come.

## What it keeps while a patch waits

A member's patch can have to [wait](../reference/patch-emails.md#patches-that-wait) until Discourse takes another topic from them. Until then, the plugin has the whole email in the forum's database, because Discourse keeps only a shortened copy of an email with no post. It's on no page of the forum, and it is in a backup that is made meanwhile. The email is gone from there once the patch is a post or is refused, which is within an hour, and when an admin anonymizes or deletes the sender's account.

## What it leaves alone

If an email quotes a notification from the forum, it may have the reader's link to unsubscribe in it, and the secret address that posts in their name. Discourse trims those from what people send. The plugin keeps patches whole, so it would publish them. It looks for the forum's keys in every patch, however a mail program has broken them up, and leaves an email that has one to Discourse.
