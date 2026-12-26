# frozen_string_literal: true

require "mail"
require_relative "../../lib/git_patches/mail_reader"
require_relative "../../lib/git_patches/patch_file"
require_relative "git_mailinfo"
require_relative "quick_git"

# An email that has a patch, and what git am has to make of the file for it. The specs
# in spec/lib/git_patches/git_am_agreement are in several files, so that they can run in
# several processes.
RSpec.shared_context "for an email with a patch" do
  let(:diff) { <<~DIFF }
     a.txt | 1 +
     1 file changed, 1 insertion(+)

    diff --git a/a.txt b/a.txt
    new file mode 100644
    index 0000000..7898192
    --- /dev/null
    +++ b/a.txt
    @@ -0,0 +1 @@
    +a
    -- 
    2.54.0

  DIFF

  def email(
    body: "Why\n---\n#{diff}",
    from: "Ada Example <ada@example.com>",
    subject: "[PATCH] Greet by name",
    type: "text/plain; charset=UTF-8",
    encoding: nil
  )
    headers = {
      "From" => from,
      "Date" => "Tue, 3 Nov 2026 10:00:00 +0000",
      "Subject" => subject,
      "Content-Type" => type,
      "Content-Transfer-Encoding" => encoding,
    }
    head = headers.compact.map { |name, value| "#{name}: #{value}\n".b }.join
    "#{head}\n".b + body.b
  end

  def polled(raw) = GitPatches::Arrival.new(bytes: raw.b, source: :pop3_poll)

  # As Discourse has the email and the plugin gets it, over POP3.
  def emailed(raw) = GitPatches::MailReader.read(raw.dup.force_encoding("UTF-8").scrub, polled(raw))

  # read: what the plugin read in the email, when it has read it already.
  # Returns the patch, which has to be offered.
  def expect_the_same(raw, read = emailed(raw))
    expect(read&.problem).to be_nil, -> { "#{read.problem}: #{read.error&.message}" }
    file = GitPatches::PatchFile.new(read.patch).to_s
    commits = GitMailinfo.read(raw)
    expect(commits.size).to eq(1)
    expect(GitMailinfo.read(file)).to eq(commits), -> { "of the file:\n#{file}" }
    read.patch
  end

  def problem_with(raw) = emailed(raw).problem
end
