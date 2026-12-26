# How to apply a patch that doesn't fit your branch

This guide shows you what to do when `git am` says `patch does not apply`. The branch has changed since the author made the patch, or the author worked on another branch.

1. Back out of the first try, so that Git is ready for another:

   ```sh
   git am --abort
   ```

2. Fetch the project's newest commits. Git can merge the patch only when your clone has the version of the files that the author changed:

   ```sh
   git fetch
   ```

3. Apply the patch again with a merge. Add `-3` to the end of the command from the forum's page:

   ```sh
   curl -fsSL https://forum.example.com/git-patches/42.patch | git am -3
   ```

What you do next depends on what Git says:

- **`Applying:` and nothing after it, or `Auto-merging` and no conflict.** The patch is applied. Review the commit with more care than usual, because Git merged it with changes that the author hadn't seen.
- **`CONFLICT`.** You and the author changed the same lines. Go on to [resolve the conflict](#resolve-the-conflict), or [ask for another version](#ask-for-another-version).
- **`sha1 information is lacking or useless`.** Your clone doesn't have the version that the patch was made from. Run `git am --abort`, and [try an older commit](#try-an-older-commit), or ask for another version.

## Resolve the conflict

1. List the files that need you:

   ```sh
   git status
   ```

2. Open each file under "Unmerged paths". Between `<<<<<<<` and `=======` is what your branch has, and from there to `>>>>>>>` is what the patch has. Write the lines as they should be, and delete the three markers.

3. Stage each file, and have Git finish the commit:

   ```sh
   git add greeting.txt
   git am --continue
   ```

The commit still has the patch's author and message, though part of the change is now yours. If you changed much, say so in the message with `git commit --amend`.

## Try an older commit

Go back to a commit from about the time that the patch was sent, and apply it there. The date of the patch is on its topic:

```sh
git switch -c try-patch main~20
curl -fsSL https://forum.example.com/git-patches/42.patch | git am
```

If it fits, merge or rebase the branch as you would any other.

## Ask for another version

The author knows the change best. Answer the topic with what the patch conflicts with, and ask for [another version](send-another-version.md) made on top of the newest commit.
