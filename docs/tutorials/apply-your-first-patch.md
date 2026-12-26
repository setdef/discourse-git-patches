# Apply your first patch

In this lesson, we take a patch that somebody sent by email and make a commit of it. Then we take the commit back, and meet a patch that doesn't fit. We do it in a practice project on your computer, so nothing here can harm anything of yours.

You need Git and a terminal. On Windows, use Git Bash.

## Make a practice project

We are Cy, who looks after a project with one file in it, a greeting. Make the project:

```sh
mkdir apply-practice
cd apply-practice
git init -b main greeting
cd greeting
git config user.name "Cy Maintainer"
git config user.email cy@example.com
echo "Hello" >greeting.txt
git add greeting.txt
git commit -m "Start with a greeting"
```

Git answers with the commit that it made:

```text
[main (root-commit) daf1490] Start with a greeting
 1 file changed, 1 insertion(+)
 create mode 100644 greeting.txt
```

The number after `root-commit` will be another one for you, here and in the rest of the lesson. Cy's name and address are set for this project alone, so your other projects keep yours.

## Read a patch

Ada has a better greeting. She made a commit in her copy of the project and sent it to the project's forum by email. On a forum, you'd get her patch as a file. Here, paste it into one, from the first line of this block to the last:

```sh
cat >../42.patch <<'EOF'
From: Ada Example <ada@example.com>
Date: Tue, 3 Nov 2026 10:00:00 +0000
Subject: [PATCH] Greet everyone

From: Ada Example <ada@example.com>

A greeting is for each person in the room.
---
 greeting.txt | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/greeting.txt b/greeting.txt
index e965047..991915b 100644
--- a/greeting.txt
+++ b/greeting.txt
@@ -1 +1 @@
-Hello
+Hello, everyone
EOF
```

Look at the parts of it. First come who wrote the change, when, and a one-line summary. Then comes Ada's reason. The line `---` ends her message. After it, Git lists the files that change, and last comes the change itself: a line that starts with `-` goes away, and a line that starts with `+` takes its place.

What do you expect `greeting.txt` to say once we apply this?

## Apply it

Hand the file to `git am`:

```sh
git am ../42.patch
```

Git says what it applies:

```text
Applying: Greet everyone
```

Now look at the file, and at the commit:

```sh
cat greeting.txt
git log -1 --format=fuller
```

You should see something like this:

```text
Hello, everyone
commit d13a11a2c76b4e9791321cf178d1113f35110e2b
Author:     Ada Example <ada@example.com>
AuthorDate: Tue Nov 3 10:00:00 2026 +0000
Commit:     Cy Maintainer <cy@example.com>
CommitDate: Sat Dec 26 11:21:22 2026 -0600

    Greet everyone

    A greeting is for each person in the room.
```

Notice the two names. Ada is the author, because she wrote the change. Cy is the committer, because he applied it. The date of the author is the one in the patch, and Ada's message is the commit's.

You didn't type a message or copy a change. One command made Ada's commit in Cy's project.

## Take it back

The commit is on your computer and nowhere else. If we don't want it, we go back to the commit before it:

```sh
git reset --hard HEAD~1
```

```text
HEAD is now at daf1490 Start with a greeting
```

Nothing of the patch is left. So you can apply a patch just to look at it, run the project with it, and drop it.

Let's do it again, the way that a forum's page has it. There, one command downloads the file and hands it straight to `git am`. Here, `cat` stands in for the download:

```sh
cat ../42.patch | git am
git log --oneline
```

Ada's commit is back, on top of Cy's. Take it back once more before you go on:

```sh
git reset --hard HEAD~1
```

## Meet a patch that doesn't fit

Projects move on while a patch waits. Change the same line that Ada changed:

```sh
echo "Good morning" >greeting.txt
git commit -a -m "Greet the morning"
```

Ada's patch takes away the line `Hello`, and there is no such line any more. What will Git do? Try it:

```sh
git am ../42.patch
```

```text
Applying: Greet everyone
error: patch failed: greeting.txt:1
error: greeting.txt: patch does not apply
Patch failed at 0001 Greet everyone
hint: Use 'git am --show-current-patch=diff' to see the failed patch
hint: When you have resolved this problem, run "git am --continue".
hint: If you prefer to skip this patch, run "git am --skip" instead.
hint: To restore the original branch and stop patching, run "git am --abort".
```

This is a normal thing to happen, and your Git may word it a little differently. The second line has the file and the line where the change didn't fit. Git didn't guess, and it changed nothing. But it's still waiting for us to decide. Ask it:

```sh
git status
```

```text
On branch main
You are in the middle of an am session.
  (fix conflicts and then run "git am --continue")
  (use "git am --skip" to skip this patch)
  (use "git am --abort" to restore the original branch)

nothing to commit, working tree clean
```

Remember "in the middle of an am session". Until it ends, Git doesn't take another patch. End it:

```sh
git am --abort
git status
```

```text
On branch main
nothing to commit, working tree clean
```

Everything is as it was before the patch.

You have applied somebody's patch, read who wrote it and who committed it, dropped it, and backed out of one that didn't fit. That is what you do with a patch on a forum. To start over, delete the folder `apply-practice`.

## Where to go next

- [How to apply a patch from a forum](../how-to/apply-a-patch.md) has the command for real patches.
- [How to apply a patch that doesn't fit your branch](../how-to/resolve-a-conflict.md) picks up where we stopped.
- [Send your first patch](send-your-first-patch.md) has you do Ada's half.
