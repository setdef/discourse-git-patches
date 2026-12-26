# frozen_string_literal: true

require "time"
require "tmpdir"
require_relative "git_clone"

# Patches that change a file in a character set other than UTF-8, as emails.
module UnlikeUTF8
  # A line of the file in each character set.
  LINES = {
    "ISO-8859-1" => "caf\xE9 \xA0\x85",
    "Shift_JIS" => "\x92\x83 \x83\x5C",
    "KOI8-R" => "\xDE\xC1\xCA",
  }.transform_values(&:b).freeze

  # What each email is, and its bytes, as git send-email writes them when it is told
  # that they are in the label's character set.
  def self.emails
    LINES
      .flat_map { |charset, line| ["UTF-8", charset].map { |label| [charset, label, line] } }
      .to_h do |charset, label, line|
        what = "#{charset} labeled #{label}"
        [what, email(line, label, id: what)]
      end
  end

  # line: the bytes of the line that the patch adds.
  # message: the bytes of the message.
  # id: what the email has in its subject and its Message-ID.
  # It was sent an hour ago: a commit of the last minute may have the time of git am.
  def self.email(line, label = "UTF-8", message: "A greeting reads warmer.", id: "a file")
    <<~EMAIL.b.sub("MESSAGE".b) { message.b }.sub("LINE".b) { line.b }
      From: Ada Example <ada@example.com>
      To: patches@example.com
      Date: #{(Time.now - 3600).rfc2822}
      Subject: [PATCH] Greet everyone by name in #{id}
      Message-ID: <#{id.tr(" ", "-")}@example.com>
      MIME-Version: 1.0
      Content-Type: text/plain; charset=#{label}
      Content-Transfer-Encoding: 8bit

      MESSAGE
      ---
       a.txt | 1 +
       1 file changed, 1 insertion(+)

      diff --git a/a.txt b/a.txt
      new file mode 100644
      --- /dev/null
      +++ b/a.txt
      @@ -0,0 +1 @@
      +LINE
      -- 
      2.54.0

    EMAIL
  end

  # Whether git am makes the same commit of the two, which it has to make.
  def self.same_commit?(email, file)
    commits = [email, file].map { |text| Dir.mktmpdir { |dir| GitClone.new(dir).commit_of(text) } }
    commits.all? && commits.uniq.one?
  end
end
