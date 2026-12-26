---
status: accepted
date: 2026-11-30
deciders: 'The maintainer decided that the plugin runs Git to read email, in place of Ruby that imitates `git am`. The AI agent acting as architect decided the rest: that Git reads the whole email, that Git also reads the patch file that the forum would serve, and that the patch is offered only when Git reads the same in both.'
---

# Git reads a patch's whole email and then its patch file, and the patch is offered only when both readings are the same

## Context and Problem Statement

`git am` of the patch file that the plugin serves has to make the commit that `git am` of the email makes. Versions 0.1.0 and 0.1.1 read the email with the mail gem, and later work added Ruby that read headers and names where `git am` reads them. `git am` takes the last of two headers, reads an HTML part as text, and drops parentheses from a name, and a parser that agrees with it about all of that is a copy of Git's. How does the plugin read a patch email so that it offers no file of which `git am` makes another commit?

## Decision Drivers

* A commit that nobody sent is the worst thing that the plugin can make. A patch that isn't offered, with the reason on its post, is better.
* `git am` of the email is what a patch file is measured by.

## Considered Options

1. Git's programs read the whole email, and then the patch file that the forum would serve, and the patch is offered only when Git reads the same in both
2. Ruby that imitates how `git am` reads email, as before
3. Git's programs read the email, and the plugin trusts the file that it writes
4. Git's programs read only the part of the email that has the patch
5. `git am` itself, in a repository

## Decision Outcome

Chosen: option 1, because `git am` of the email is the ground truth, and Ruby that imitates it agrees with it only where somebody thought to look. In comparisons made before the decision, whose scripts aren't in the repository, that Ruby gave another result than `git am` for 11 of 26 emails chosen to be difficult, and for 128 of 3,260 invented emails. A throwaway experiment that ran Git gave another result for 4 of the 26, and of the 128 it matched `git am` for 76, refused 22, and differed for 30. The deciders recorded that running Git saves little code, and that this was no reason.

Option 2 lost for those results, and because a parser that agrees with Git everywhere is a copy of Git's, which has to keep up with Git. Option 3 lost because a fault in writing the file would make a commit that nobody sent, where with Git reading the file the same fault keeps the patch from being offered. Option 4 lost because Git would make another commit than `git am` makes of the email, and people who compare the two couldn't tell which to believe. Option 5 lost because `git am` needs a repository, and writes a stranger's files in it, while the programs that it reads email with, `git mailsplit` and `git mailinfo`, need no repository. No library for Git was an option, since the libraries that read repositories don't read email.

How it works is in [docs/contributors/README.md](../contributors/README.md#two-programs-for-each-patch-twice), under "Two programs for each patch, twice", "Git as it is, without a library for Git", "A whole email for Git", and "A look at the email before Git gets it".

Confidence: the record states none. The checks under Confirmation show that Git reads each offered file as it reads its email, for the cases in the specs, and that `git am` makes the same commit of both for thousands of invented emails, with the Git that runs the checks. The comparison with option 2 is recorded only as its results, so a reader can't repeat it, and no measurement of options 3 to 5 is recorded. Unproven: that emails nobody invented behave as the invented ones do, and that the Git a reviewer runs reads a file as the Git on the forum's server does.

### Consequences

* Good, because a fault in how the plugin reads an email or writes its file keeps the patch from being offered, with a reason on its post, where it would have made a commit that nobody sent.
* Bad, because Git gets an email's HTML, its attachments, and a mailing list's footer, and they end up in the patch and on the page.
* Bad, for whoever runs the forum, because Git 2.47 or later has to be on the forum's server, and runs on what strangers send.
* Bad, because each email that looks like a patch starts Git's programs for the email and again for the file. The deciders put the cost at 29 ms for a small email on Linux, measured once, in the experiment.
* Bad, for whoever maintains the plugin, because Git can fail, crash, hang, write without end, or be missing, and the plugin has to confine it and handle each of those.
* Neutral, because the plugin still decides in Ruby what is a patch before Git runs, so most email starts no program, and a patch that Git can't read gets a post with a reason.

### Confirmation

[spec/lib/git_patches/patch_reader_spec.rb](../../spec/lib/git_patches/patch_reader_spec.rb) fails when a patch is offered though Git reads its file otherwise than its email, and when Git that fails, crashes, hangs, writes without end, or is missing leaves anything but a patch that isn't offered. The specs in `spec/lib/git_patches/git_am_agreement`, which share [spec/lib/git_am_agreement.rb](../../spec/lib/git_am_agreement.rb), fail when Git reads an offered file otherwise than its email, for each case in them. `bundle exec rspec spec/lib` runs all of these specs. `bundle exec ruby bin/compare-with-git-am` has `git am` apply each of 2,000 invented emails and its file, and exits 1 when one that is offered makes another commit. `bundle exec rake everything` runs all of these, as [docs/contributors/evidence.md](../contributors/evidence.md#checks-to-run) says.

## More Information

Where the plugin keeps the patch that it reads is the decision in [ADR 0001](0001-keep-a-patch-apart-from-its-post.md).
