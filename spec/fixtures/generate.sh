#!/usr/bin/env bash
# Rebuilds the email fixtures in spec/fixtures/emails from commits made in a
# scratch repository by invented people at example.com.
set -euo pipefail

out="$(cd "$(dirname "$0")" && pwd)/emails"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null TZ=UTC
export GIT_FORMAT_PATCH_SIGNATURE="$(git --version | cut -d" " -f3)"
export GIT_AUTHOR_NAME="Ada Example" GIT_AUTHOR_EMAIL="ada@example.com"
export GIT_COMMITTER_NAME="Ada Example" GIT_COMMITTER_EMAIL="ada@example.com"

commit() {
  export GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1"
  shift
  git -C "$work" add -A
  git -C "$work" commit -q "$@"
}

git -C "$work" init -q -b main

cat >"$work/greeting.rb" <<'RUBY'
def greeting
  "Hello"
end
RUBY
commit "2026-11-02T10:00:00Z" -m "Add a greeting"

cat >"$work/greeting.rb" <<'RUBY'
def greeting(name)
  "Hello, #{name}"
end
RUBY
commit "2026-11-03T10:00:00Z" -m "Greet by name" -m "A greeting reads warmer with the reader's name in it.

Signed-off-by: Ada Example <ada@example.com>"

printf '# Greeting\n\n```ruby\ngreeting("Ada")\n```\n' >"$work/GUIDE.md"
commit "2026-11-04T10:00:00Z" -m "Document the greeting"

cat >"$work/GUIDE.md" <<'MARKDOWN'
# Greeting

```ruby
greeting("Ada")
```

Fence a fence with more backticks:

`````markdown
````ruby
greeting("Zoë")
````
`````

~~~~
Tildes fence code too.
~~~~
MARKDOWN
commit "2026-11-05T10:00:00Z" -m "Show nested fences in the guide"

cat >"$work/greeting.rb" <<'RUBY'
def greeting(name)
  "Hello, #{name}!"
end
RUBY
GIT_AUTHOR_NAME="Zoë Example" GIT_AUTHOR_EMAIL="zoe@example.com" \
  commit "2026-11-06T10:00:00Z" -m "Exclaim the greeting" -m "Signed-off-by: Zoë Example <zoe@example.com>"

cat >"$work/greeting.rb" <<'RUBY'
# Greets someone by name.
def greeting(name)
  "Hello, #{name}!"
end
RUBY
GIT_AUTHOR_NAME="Zoë :smile: *Example* [b]@reviewer[/b]" GIT_AUTHOR_EMAIL="zoe@example.com" \
  commit "2026-11-06T10:00:00Z" --cleanup=whitespace -F - <<'MESSAGE'
Write *markup* in a message about `greeting`

Each line below means something to Markdown, BBCode, or Discourse.

# A heading
> A quote
*emphasis*, _emphasis_, and **strong**
[a link](https://example.com/link)
![an image](https://example.com/image.png)
<b>bold</b> &amp; <i>italic</i>
[quote]A quote in BBCode[/quote]
[details=Summary]Hidden text[/details]
See #announcements, :smile:, and :) here.
Thanks, @reviewer, for the review.

https://example.com/onebox

    an indented line
    - a list item
    1. a numbered item

```
A line of three backticks opens a code block.

Cc: @reviewer
Signed-off-by: Zoë :smile: *Example* [b]@reviewer[/b] <zoe@example.com>
MESSAGE

mbox_to_eml() {
  # Drops the mbox "From <sha> <date>" line that git format-patch writes first.
  tail -n +2 "$1"
}

patches="$work/out"
git -C "$work" format-patch -q --signature="$GIT_FORMAT_PATCH_SIGNATURE" --to=patches@example.com --thread --cover-letter \
  -o "$patches/series" HEAD~5..HEAD~2
mbox_to_eml "$patches/series/0000-cover-letter.patch" |
  sed -e 's/\*\*\* SUBJECT HERE \*\*\*/Greet people by name/' \
    -e 's/\*\*\* BLURB HERE \*\*\*/This series greets people by name and documents how./' \
    >"$out/cover_letter.eml"
mbox_to_eml "$patches/series/0002-Document-the-greeting.patch" >"$out/series_member.eml"

git -C "$work" format-patch -q --signature="$GIT_FORMAT_PATCH_SIGNATURE" --to=patches@example.com -o "$patches/single" -1 HEAD~4
mbox_to_eml "$patches/single/0001-Greet-by-name.patch" >"$out/single.eml"

git -C "$work" format-patch -q --signature="$GIT_FORMAT_PATCH_SIGNATURE" --to=patches@example.com -o "$patches/fences" -1 HEAD~2
mbox_to_eml "$patches/fences/0001-Show-nested-fences-in-the-guide.patch" >"$out/fences.eml"

git -C "$work" format-patch -q --signature="$GIT_FORMAT_PATCH_SIGNATURE" --to=patches@example.com --from="Ada Example <ada@example.com>" \
  -o "$patches/other" -1 HEAD~1
mbox_to_eml "$patches/other/0001-Exclaim-the-greeting.patch" >"$out/other_author.eml"

git -C "$work" format-patch -q --signature="$GIT_FORMAT_PATCH_SIGNATURE" --to=patches@example.com --from="Ada Example <ada@example.com>" \
  -o "$patches/markup" -1 HEAD
mbox_to_eml "$patches/markup/0001-Write-markup-in-a-message-about-greeting.patch" >"$out/markup.eml"

cat >"$out/reply.eml" <<'EMAIL'
From: Cy Reviewer <cy@example.com>
To: patches@example.com
Subject: Re: [PATCH] Greet by name
Date: Sat, 7 Nov 2026 09:00:00 +0000
Message-ID: <reply-1@example.com>
MIME-Version: 1.0
Content-Type: text/plain; charset=UTF-8

Looks good to me. One question: should the greeting end with a period?

On Tue, 3 Nov 2026 at 10:00, Ada Example <ada@example.com> wrote:
> A greeting reads warmer with the reader's name in it.
>
> Signed-off-by: Ada Example <ada@example.com>
> ---
>  greeting.rb | 4 ++--
>  1 file changed, 2 insertions(+), 2 deletions(-)
>
> diff --git a/greeting.rb b/greeting.rb
EMAIL
