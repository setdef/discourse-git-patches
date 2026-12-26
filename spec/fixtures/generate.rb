# frozen_string_literal: true

# Rebuilds the email fixtures in spec/fixtures/emails from commits made in a
# scratch repository by invented people at example.com.
#
# Usage: ruby spec/fixtures/generate.rb

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

# A scratch repository, and the emails that git makes of its commits.
class FixtureRepository
  OUT = File.join(__dir__, "emails")
  ADA = "Ada Example <ada@example.com>"
  ZOE = "Zoë Example <zoe@example.com>"
  ENVIRONMENT = {
    "GIT_CONFIG_GLOBAL" => File::NULL,
    "GIT_CONFIG_SYSTEM" => File::NULL,
    "TZ" => "UTC",
    "GIT_AUTHOR_NAME" => "Ada Example",
    "GIT_AUTHOR_EMAIL" => "ada@example.com",
    "GIT_COMMITTER_NAME" => "Ada Example",
    "GIT_COMMITTER_EMAIL" => "ada@example.com",
  }.freeze

  def initialize(folder)
    @folder = folder
    FileUtils.mkdir_p(folder)
    git("init", "-q", "-b", "main")
    git("config", "core.autocrlf", "false")
    git("config", "user.name", "Ada Example")
    git("config", "user.email", "ada@example.com")
  end

  def write(name, text) = File.binwrite(File.join(@folder, name), text)

  def commit(message, date:, author: ADA)
    dates = { "GIT_AUTHOR_DATE" => date, "GIT_COMMITTER_DATE" => date }
    git("add", "-A")
    options = ["--allow-empty", "--cleanup=whitespace", "--author=#{author}", "-F", "-"]
    git("commit", "-q", *options, stdin: message, env: dates)
  end

  # The emails that git format-patch writes, without the line it starts an mbox with.
  def format_patch(*options)
    signature = "--signature=#{git("--version").split[2]}"
    mbox = git("format-patch", "-q", "--stdout", signature, "--to=patches@example.com", *options)
    mbox.split(/^From \h{40} Mon Sep 17 00:00:00 2001\n/).drop(1)
  end

  # The email that git send-email hands to a program that keeps it, without the
  # line that says which version sent it.
  def send_email(*options)
    keeper = File.join(@folder, "..", "keep.rb")
    email = File.join(@folder, "..", "kept.eml")
    File.write(keeper, "File.binwrite(#{email.dump}, $stdin.binmode.read)")
    git(
      "send-email",
      "--quiet",
      "--confirm=never",
      "--suppress-cc=all",
      "--to=patches@example.com",
      "--from=#{ADA}",
      "--sendmail-cmd=\"#{RbConfig.ruby}\" \"#{keeper}\"",
      *options,
      "-1",
    )
    File.binread(email).lines.grep_v(/\AX-Mailer:/).join
  end

  # Keeps no address but an invented one. Git can be set up to put its user's
  # address in an email, whatever these scripts ask of it.
  def self.keep(name, email)
    real = email.b.scan(/[\w.+-]+@[\w-]+(?:\.[\w-]+)+/n).grep_v(/@example\.com\z/n)
    raise "#{name} has an address that isn't at example.com" if real.any?
    File.binwrite(File.join(OUT, "#{name}.eml"), email)
  end

  private

  def git(*arguments, stdin: "", env: {})
    command = ["git", "-C", @folder, *arguments]
    output, error, status =
      Open3.capture3(ENVIRONMENT.merge(env), *command, stdin_data: stdin, binmode: true)
    raise "git #{arguments.first} failed:\n#{error}" unless status.success?
    output
  end
end

GREETING = "def greeting(name)\n  \"Hello, \#{name}\"\nend\n"

NESTED_FENCES = <<~MARKDOWN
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

MARKUP_AUTHOR = "Zoë :smile: *Example* [b]bold[/b] #announcements <zoe@example.com>"
MARKUP_MESSAGE = <<~MESSAGE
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
  Signed-off-by: #{MARKUP_AUTHOR}
MESSAGE

REPLY = <<~EMAIL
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

def formatted(repository)
  repository.write("greeting.rb", "def greeting\n  \"Hello\"\nend\n")
  repository.commit("Add a greeting\n", date: "2026-11-02T10:00:00Z")

  repository.write("greeting.rb", GREETING)
  why = "A greeting reads warmer with the reader's name in it."
  sign = "Signed-off-by: Ada Example <ada@example.com>"
  repository.commit("Greet by name\n\n#{why}\n\n#{sign}\n", date: "2026-11-03T10:00:00Z")

  repository.write("GUIDE.md", "# Greeting\n\n```ruby\ngreeting(\"Ada\")\n```\n")
  repository.commit("Document the greeting\n", date: "2026-11-04T10:00:00Z")

  repository.write("GUIDE.md", NESTED_FENCES)
  repository.commit("Show nested fences in the guide\n", date: "2026-11-05T10:00:00Z")

  zoe = FixtureRepository::ZOE
  repository.write("greeting.rb", GREETING.sub("}\"", "}!\""))
  message = "Exclaim the greeting\n\nSigned-off-by: #{zoe}\n"
  repository.commit(message, date: "2026-11-06T10:00:00Z", author: zoe)

  repository.write("greeting.rb", "# Greets someone by name.\n#{GREETING.sub("}\"", "}!\"")}")
  repository.commit(MARKUP_MESSAGE, date: "2026-11-06T10:00:00Z", author: MARKUP_AUTHOR)
end

def keep_formatted(repository)
  from = "--from=#{FixtureRepository::ADA}"
  cover, _first, member = repository.format_patch("--thread", "--cover-letter", "HEAD~5..HEAD~2")
  cover = cover.sub("*** SUBJECT HERE ***", "Greet people by name")
  blurb = "This series greets people by name and documents how."
  FixtureRepository.keep("cover_letter", cover.sub("*** BLURB HERE ***") { blurb })
  FixtureRepository.keep("series_member", member)
  { "single" => "HEAD~4", "fences" => "HEAD~2" }.each do |name, commit|
    FixtureRepository.keep(name, repository.format_patch("-1", commit).first)
  end
  { "other_author" => "HEAD~1", "markup" => "HEAD" }.each do |name, commit|
    FixtureRepository.keep(name, repository.format_patch(from, "-1", commit).first)
  end
  FixtureRepository.keep("reply", REPLY)
end

QUOTED = "--transfer-encoding=quoted-printable"
SENT = [
  ["other_author", "a.md", "```\ncafé\n```\n", "Add a café\n\nIt's *open*, @reviewer.\n"],
  ["long_line", "b.txt", "x = 1 " * 400, "Add a line too long for email\n"],
  ["binary", "c.png", "\x89PNG\x00\x01\x02".b, "Add a picture\n"],
  ["mbox_text", "d.txt", "From x\n---\n=3D\n>From\n", "From here, =3D and --- are text\n"],
  ["crlf", "e.bat", "a = 1\r\nb\r\n", "Add a file with CRLF line endings\n"],
  ["latin1", "f.txt", "caf\xE9\n".b, "Add a menu in Latin-1\n"],
  ["latin1_quoted", "g.txt", "caf\xE9\n".b, "Add a menu in Latin-1\n", QUOTED],
  ["utf8", "h.txt", "Zoë — café\n", "Add a menu\n\n— Zoë\n"],
  ["utf8_quoted", "i.txt", "Zoë — café\n", "Add a menu\n\n— Zoë\n", QUOTED],
  ["utf8_base64", "j.txt", "Zoë — café\n", "Add a menu\n\n— Zoë\n", "--transfer-encoding=base64"],
].freeze

def keep_sent(repository)
  repository.commit("Start\n", date: "2026-11-07T10:00:00Z")
  SENT.each do |name, file, text, message, *options|
    author = name.match?(/other_author|utf8/) ? FixtureRepository::ZOE : FixtureRepository::ADA
    repository.write(file, text)
    repository.commit(message, date: "2026-11-07T10:00:00Z", author: author)
    FixtureRepository.keep("sent_#{name}", repository.send_email(*options))
  end
end

Dir.mktmpdir do |folder|
  repository = FixtureRepository.new(File.join(folder, "formatted"))
  formatted(repository)
  keep_formatted(repository)
  keep_sent(FixtureRepository.new(File.join(folder, "sent")))
end
