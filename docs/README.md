# Documentation

discourse-git-patches is a Discourse plugin for forums that take patches by email. It posts an email in `git format-patch` form whole, with the diff in a code block, and offers each patch as a file for `git am`.

## Where to start

| You want to | Start with |
| - | - |
| Learn what a patch is by using one | [Apply your first patch](tutorials/apply-your-first-patch.md) |
| Send a patch to a forum | [How to send a patch to a forum](how-to/send-a-patch.md), or [Send your first patch](tutorials/send-your-first-patch.md) if you never have |
| Try a patch that you found on a forum | [How to apply a patch from a forum](how-to/apply-a-patch.md) |
| Take patches on your forum | [How to set up a forum that takes patches](how-to/accept-patches.md) |
| Deal with a warning on your forum's dashboard | [How to check who sends your forum's email](check-senders.md) |
| Find out what a message means | [Messages](reference/messages.md) |
| Write a script against the plugin | [Public API](reference/public-api.md) |

## The four kinds of page

- [Tutorials](tutorials/README.md) are lessons. You learn by doing, in a practice project, and nothing can go wrong.
- [How-to guides](how-to/README.md) have the steps of one task, for people who send patches, people who apply them, and a forum's staff.
- [Reference](reference/README.md) says exactly what the plugin does, and what Discourse does with email.
- [Explanation](explanation/README.md) says why, for when you have time to read.

## Help and mistakes

Ask in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches) of the setdef forum. If a page is wrong or unclear, say so there too. To report a security problem, follow the [security policy](../SECURITY.md).

To change the plugin, start with [Working on discourse-git-patches](../CONTRIBUTING.md).
