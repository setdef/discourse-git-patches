---
status: accepted
date: 2026-12-26
deciders: 'The maintainer set the requirements, in https://github.com/setdef/discourse-git-patches/issues/25. The AI agent acting as architect accepted option 1, and decided that an email is kept only once a limit holds it back, that nothing runs for other posts, and that patches wait in the order in which they were sent. The AI agent that did the work proposed the options and decided the rest.'
---

# A patch that a limit of Discourse's holds back waits in a table, and Discourse receives its whole email again

## Context and Problem Statement

Discourse limits how often a member can start a topic, and how many they can start in a day. When a member sends a series of patches at once, the first becomes a topic, and `Email::Receiver` raises an error for the second. By then, Discourse has a record of the second email, so it takes a later try for a copy, and doesn't make a post of it. It doesn't try again at all for an email that it polls for. Nobody tells the sender. Where does the plugin step in, so that each patch becomes a post, or its sender learns why it didn't?

## Decision Drivers

* Each patch is a post, or its sender has an answer that says why it isn't, within an hour of its arrival, however the email came. That holds when the forum restarts, and when an admin turns the plugin off.
* An email never makes two posts, even when a later Discourse tries again by itself.
* The limits still hold back somebody who floods the forum.
* The post and the patch file of a patch that waited are those of one that didn't.
* Other emails, and posts that aren't patches, get what they get without the plugin, at the same cost.
* When a later Discourse changes what this rests on, a check fails.

## Considered Options

1. The plugin catches the limit's error in `Email::Receiver`, keeps the email in a table of the database, and has Discourse receive the whole email again when the limit is over
2. The plugin removes Discourse's record of the email, so that Discourse's second try works
3. The plugin sleeps in `Email::Receiver` until the limit is over
4. The plugin has Discourse make the posts of patches with no limit
5. A handler of `NewPostManager` keeps the post that Discourse made of the email, and adds it later
6. The plugin queues each email that waits in Sidekiq, with no table

## Decision Outcome

Chosen: option 1, because it works for every way that an email comes, leaves every decision about a post to Discourse at the moment that the post is made, and doesn't depend on a queue in Redis. Each try is under Discourse's limits. Before each, the plugin looks for a post or a queued post that has the email already, which Discourse saves with either, so a forum that stopped between a post and the end of its try doesn't make a second.

Option 2 lost because Discourse's second try comes at once, and Sidekiq then makes three more within minutes, so the later patches of a longer series would still be lost, with no answer and in any order. An email that Discourse polls for would have no second try. Option 3 lost because a series would occupy the few threads that all of a forum's jobs share, and because a restart ends the wait. Option 4 lost because nothing would hold back a flood. Option 5 uses the one public way in, and lost because the plugin would have to copy what `Email::Receiver` does after it makes a post, such as linking it to the email and telling people, and could drift from it with no check failing. Option 6 lost because Sidekiq loses a job that is running when its process is killed, and because the patches of a member couldn't wait in an order.

How it works is in [docs/contributors/README.md](../contributors/README.md#the-whole-email-again), under "The whole email again", "A look for the post before another try", and "Patches in the order of their dates".

Confidence: the specs under Confirmation show that it works, in the Discourse that the plugin is tested in, with a job that is interrupted in place of a server that loses power. The options were compared by reading Discourse's source. Only the chosen one was built.

### Consequences

* Good, because a member can send a series all at once, and an admin has nothing to set.
* Bad, because Git reads the email again at each try, and the whole email is in the database once more while it waits.
* Bad, for whoever runs the forum, because a patch that waits when the plugin is removed, and not only turned off, is lost.
* Bad, for whoever maintains the plugin, because it depends on more of `Email::Receiver` and of what Discourse saves, and any version of Discourse can change those.
* Neutral, because a member's other topics count toward the same limits, so an ordinary email of theirs can come too soon after a patch that waited.

### Confirmation

[spec/integration/waiting_email_spec.rb](../../spec/integration/waiting_email_spec.rb) fails when a patch of a member's series is lost, is posted twice, or is posted before a limit allows it; when one is neither a post nor answered after an hour; when a job that is interrupted, or turning the plugin off, loses one; and when another email or post touches the table. `ruby bin/rspec-in-discourse` runs it. The [daily check in the newest Discourse](../contributors/evidence.md#when-each-check-runs) does too, and files an issue when it fails.

## More Information

How a patch is kept once it has a post is the decision in [ADR 0001](0001-keep-a-patch-apart-from-its-post.md).
