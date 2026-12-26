# Send your first patch

In this lesson, we make a commit, send it as an email, and read what we sent. Then we send a better version. The emails go into a file on your computer in place of a mail server, so nobody gets them, and you can send as many as you like.

You need Git and a terminal. On Windows, use Git Bash. Check that your Git can send email:

```sh
git send-email -h
```

You should see lines that start with `git send-email [<options>]`. If Git says that `send-email` isn't a Git command, install the package `git-email` with your system's package manager.

## Make a practice project

We are Ada, and we have a copy of a project with one file in it, a greeting. Make it:

```sh
mkdir send-practice
cd send-practice
git init -b main greeting
cd greeting
git config user.name "Ada Example"
git config user.email ada@example.com
echo "Hello" >greeting.txt
git add greeting.txt
git commit -m "Start with a greeting"
```

Ada's name and address are set for this project alone.

## Make a commit to send

A patch is one commit, so we start with one. Change the greeting, and commit it with a summary and a reason:

```sh
echo "Hello, everyone" >greeting.txt
git commit -a -m "Greet everyone" -m "A greeting is for each person in the room."
```

```text
[main d37032d] Greet everyone
 1 file changed, 1 insertion(+), 1 deletion(-)
```

The summary will be the subject of the email, and the reason will be its text. They are all that a reader has to go on, so in a real patch, they're worth your time.

## Send it

For practice, tell Git to put each email in the file `outbox.eml` in place of sending it. This setting is for the lesson. With a real mail server, you don't need it.

```sh
git config sendemail.sendmailCmd 'cat >../outbox.eml; :'
```

Now send the newest commit to a forum:

```sh
git send-email --to=patches@forum.example.com -1
```

Here, `-1` means one commit. Git shows you the start of the email, and asks:

```text
From: Ada Example <ada@example.com>
To: patches@forum.example.com
Cc: Ada Example <ada@example.com>
Subject: [PATCH] Greet everyone

Send this email? ([y]es|[n]o|[e]dit|[q]uit|[a]ll):
```

You'll see a few more lines than these. Git asks because it added a line `Cc:` to the email, so that the author of the patch gets a copy. This is the moment to look at `To:` and `Subject:`, since nobody can take an email back. Type `y` and press Enter.

```text
OK. Log says:
Result: OK
```

Between those two lines, Git repeats the start of the email. The last one says that it went out.

## Read what you sent

Open the email:

```sh
cat ../outbox.eml
```

```text
From: Ada Example <ada@example.com>
To: patches@forum.example.com
Cc: Ada Example <ada@example.com>
Subject: [PATCH] Greet everyone
Date: Sat, 26 Dec 2026 11:21:23 -0600
Message-ID: <20261226172123.15980-1-ada@example.com>
X-Mailer: git-send-email 2.54.0
MIME-Version: 1.0
Content-Transfer-Encoding: 8bit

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
-- 
2.54.0
```

Find the parts of the commit in it. The summary is in `Subject:`, after `[PATCH]`. The reason comes first in the text, down to the line `---`. After that line are the files that change, and the change. The whole commit is in this one email, and `git am` can make the same commit of it anywhere.

A forum with discourse-git-patches makes a topic of such an email. Its title is the subject, its text is the message, and the change is shown under it with a link to the patch as a file.

## Send a better version

Somebody answers that a greeting should end with a period. We don't send a second commit that repairs the first. We change the commit, and send it again as version 2:

```sh
echo "Hello, everyone." >greeting.txt
git commit -a --amend --no-edit
git send-email -v2 --to=patches@forum.example.com -1
```

Before you type `y`, find the line `Subject:`. What is different?

```text
Subject: [PATCH v2] Greet everyone
```

The `v2` tells readers which patch to look at. Send it, and look at the last lines of the email:

```sh
tail -6 ../outbox.eml
```

```text
@@ -1 +1 @@
-Hello
+Hello, everyone.
-- 
2.54.0
```

The patch still starts from `Hello`, as the first version did. Version 2 takes the place of version 1, so a maintainer applies this one alone.

You have made a patch, sent it, read it as its reader will, and sent another version of it. The commands are the same for a real forum, except that Git needs a mail server to send through. To start over, delete the folder `send-practice`.

## Where to go next

- [How to send a patch to a forum](../how-to/send-a-patch.md) starts with the mail server.
- [How to send another version of a patch](../how-to/send-another-version.md) has more on `v2`.
- [Apply your first patch](apply-your-first-patch.md) has you do the maintainer's half.
