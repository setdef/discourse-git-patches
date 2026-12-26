# About who a patch is from

A patch on a forum has two names, and they answer different questions. The account on the post is the **sender**: the address that the email came from, as far as Discourse can tell. The name after "Author:" is the **author**: the person who wrote the change, by the sender's word. After you apply it, there is a third, the **committer**, and that's you.

Often the first two are one person. They don't have to be. A maintainer passes on a colleague's work, or a contributor repairs somebody's old patch and leaves their name on it. Git was made for this, and the forum doesn't question it.

## Nobody has checked the author

An author is a line of text that the sender wrote. The option `--author` of `git commit` takes any name. Neither Git, nor Discourse, nor the plugin asks whether it's true, on a forum or anywhere else. If your project needs to know who wrote a change, for its license or its credits, ask the sender. A `Signed-off-by:` line is the sender's word as well, written down.

## The sender may be anyone, too

It surprises people that the sender is no better, at first. The `From:` line of an email is as free as the return address on an envelope. By itself, Discourse believes it, and posts the email as the member whose address is on it. An admin's address works too.

What mail has against this is DMARC. A domain can publish which servers may send its email, and what to do about the rest. The server that receives an email compares, and writes what it found in a header, `Authentication-Results:`. Discourse can read that header, once an admin has told it which server's word to take. The name matters, because a sender can write such a header as well as a server can. The [guide to checking senders](../check-senders.md) sets it up.

## What the check stops, and what it doesn't

With the check on, an email that fails DMARC doesn't become a post. It waits for a moderator. So somebody who writes a Gmail address in `From:`, and doesn't send through Gmail, is caught.

These get through:

- **Addresses of domains without DMARC.** Many domains don't publish anything. For them, the server has nothing to compare with, and Discourse posts the email. Refusing them all would lock out many honest people.
- **People on the same domain,** if their mail provider lets one write another's address.
- **Someone who has broken into the account.** The email is then genuine, as far as any server can tell.
- **Every email to a category that mirrors a mailing list.** A mailing list sends on other people's email, and often changes it on the way, so honest email from a list fails DMARC. Discourse doesn't check there at all. Whoever runs such a category relies on the list, or on their mail server, to do it.

The check also says nothing about the author. A sender whose email passes can still put any name in the patch.

## What to go by instead

A maintainer who applies patches has always had the better test at hand, and that's the change. Read it. A good change from an unknown sender is still good, and a bad one signed by a friend may not be the friend's. If a patch comes in the name of someone you know, and touches something that matters, ask them in a way that doesn't go through email.

This is also why the plugin only warns an admin whose forum checks nothing, and takes patches there all the same. Refusing them would stop no forgery. Discourse would post the same email, under the same name, without the diff.
