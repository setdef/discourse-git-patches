# frozen_string_literal: true

require "timeout"

# What a stranger can put in an email. The plugin must never lose, or fail on,
# an email that Discourse takes without it.
RSpec.describe "A hostile or malformed email" do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
    stub_request(:any, /.*/).to_return(status: 404)
  end

  let(:headers) do
    {
      "From" => "Ada Example <ada@example.com>",
      "To" => "patches@example.com",
      "Date" => "Tue, 3 Nov 2026 10:00:00 +0000",
      "Subject" => "[PATCH] Greet everyone by name",
    }
  end

  let(:patch_body) { <<~BODY }
      A greeting reads warmer with a name in it.
      ---
       a.txt | 1 +
       1 file changed, 1 insertion(+)

      diff --git a/a.txt b/a.txt
      index 0000000..7898192 100644
      --- a/a.txt
      +++ b/a.txt
      @@ -0,0 +1 @@
      +a
    BODY

  def email(body: patch_body, **changes)
    fields = headers.merge(changes.transform_keys { |name| name.to_s.tr("_", "-") }).compact
    head = fields.map { |name, value| "#{name}: #{value}\n".b }.join
    head + "Message-ID: <#{SecureRandom.hex}@example.com>\n\n".b + body.b
  end

  # Guards against a hang, and measures no speed. The plugin limits Git to 20
  # seconds, and this limit covers all of Discourse's work as well, so it has
  # room for a busy machine above that.
  let(:hang_guard_seconds) { 60 }

  # The post an email makes, or the error Discourse refuses it with.
  def outcome(raw, plugin: true, source: :pop3_poll)
    SiteSetting.git_patches_enabled = plugin
    Timeout.timeout(hang_guard_seconds) { Email::Receiver.new(raw, source: source).process! }
  rescue Timeout::Error
    raise
  rescue StandardError => e
    e.class
  end

  def patch_in(post) = GitPatches::SavedPatch.of(Post.find(post.id))

  def with_own_id(raw) =
    raw.sub(/^Message-ID: .*$/) { "Message-ID: <#{SecureRandom.hex}@example.com>" }

  def expect_post(raw, **options) =
    outcome(raw, **options).tap { |post| expect(post).to be_a(Post) }

  def expect_taken(raw, **options)
    expect_post(with_own_id(raw), plugin: false, **options)
    expect_post(raw, **options)
  end

  def expect_refused_alike(raw)
    without = outcome(with_own_id(raw), plugin: false)
    expect(without).to be_a(Class)
    expect(outcome(raw)).to eq(without)
  end

  describe "in its headers" do
    {
      "bytes that aren't UTF-8 in the subject" => "Greet \xFF\xFE everyone by name",
      "an encoded subject that isn't UTF-8" => "=?UTF-8?Q?Greet_=FF=FE_everyone_by_name?=",
      "an encoded NUL in the subject" => "=?UTF-8?Q?Greet_=00_everyone_by_name?=",
      "an encoded line break and header in the subject" =>
        "=?UTF-8?Q?Greet_everyone=0AFrom:_Eve_<eve@example.com>?=",
      "an unknown charset in the subject" => "=?x-none?Q?Greet_everyone_by_name?=",
      "a subject of 100,000 characters" => "[PATCH] #{"a" * 100_000}",
      "a subject of 100,000 opening brackets" => "#{"[" * 100_000} Greet",
      "a subject of 50,000 empty brackets" => "#{"[]" * 50_000} Greet",
    }.each do |what, subject|
      it("takes a subject: #{what}") { expect_taken(email(Subject: subject)) }
    end

    {
      "bytes that aren't UTF-8 in the sender's name" => "Ada \xFF <ada@example.com>",
      "2,000 senders" => (["ada@example.com"] * 2_000).join(", "),
      "an address in the sender's name" => '"Eve <eve@example.com>" <ada@example.com>',
    }.each { |what, from| it("takes a sender: #{what}") { expect_taken(email(From: from)) } }

    { "a date in the year 99999" => "Tue, 3 Nov 99999 10:00:00 +0000" }.each do |what, date|
      it("takes a date: #{what}") { expect_taken(email(Date: date)) }
    end

    it "takes a header given twice" do
      raw = email
      %w[From Date Subject].each { |name| raw = "#{name}: #{headers[name]}\n" + raw }
      expect_taken(raw)
    end
  end

  describe "in its body's encoding" do
    {
      "an unknown charset" => ["text/plain; charset=x-none", nil],
      "UTF-16 declared for ASCII" => ["text/plain; charset=utf-16", nil],
      "UTF-7" => ["text/plain; charset=utf-7", nil],
      "broken base64" => ["text/plain; charset=utf-8", "base64"],
      "a content type that doesn't parse" => [";;;==", nil],
    }.each do |what, (type, encoding)|
      it "takes #{what}" do
        changes = { Content_Type: type, Content_Transfer_Encoding: encoding }.compact
        expect_taken(email(**changes))
      end
    end

    it "takes bytes that aren't UTF-8" do
      expect_taken(email(body: "#{patch_body}+caf\xE9\n"))
    end

    it "takes a NUL in base64" do
      body = ["#{patch_body}+\0\n"].pack("m")
      expect_taken(email(body: body, Content_Transfer_Encoding: "base64"))
    end
  end

  describe "that Discourse refuses, and the plugin refuses for the same reason" do
    {
      "no sender" => {
        From: nil,
      },
      "a group for a sender" => {
        From: "undisclosed:;",
      },
      "an encoded NUL in the sender's name" => {
        From: "=?UTF-8?Q?Ada=00?= <ada@example.com>",
      },
      "a sender's name of 100,000 characters" => {
        From: "#{"A" * 100_000} <ada@example.com>",
      },
      "no date" => {
        Date: nil,
      },
      "a date that isn't one" => {
        Date: "whenever; $(reboot)",
      },
      "an unknown transfer encoding" => {
        Content_Transfer_Encoding: "x-none",
      },
      "a multipart type with no boundary" => {
        Content_Type: "multipart/mixed",
      },
      "an attached email's type" => {
        Content_Type: "message/rfc822",
      },
      "a NUL in its body" => {
        body: "Hello everyone\n+\0\n",
      },
    }.each { |what, changes| it("has #{what}") { expect_refused_alike(email(**changes)) } }
  end

  it "refuses as Discourse does an email with HTML whose plain text can't be decoded" do
    body = <<~BODY
      --b
      Content-Type: text/plain; charset=utf-8
      Content-Transfer-Encoding: x-none

      #{patch_body}
      --b
      Content-Type: text/html; charset=utf-8

      <p>Hello everyone, this is the patch I promised.</p>
      --b--
    BODY
    expect_refused_alike(email(body: body, Content_Type: "multipart/alternative; boundary=b"))
  end

  describe "with a patch that can't be offered" do
    def reason_in(post)
      Nokogiri::HTML5.fragment(post.reload.cooked).at_css("p.git-patches-problem")&.text
    end

    def expect_reason(raw, problem)
      post = expect_taken(raw)
      expect(reason_in(post)).to include(I18n.t("git_patches.problems.#{problem}"), "staff")
      expect(patch_in(post)).to be_nil
      expect(post.cooked).not_to include("lang-diff")
      expect(post.raw_email).to eq(raw)
      post
    end

    def base64(body, charset: "utf-8")
      type = "text/plain; charset=#{charset}"
      email(body: [body.b].pack("m"), Content_Type: type, Content_Transfer_Encoding: "base64")
    end

    it "says so when its message or its subject isn't text in its charset" do
      post = expect_reason(base64("caf\xE9\n".b + patch_body.b), :charset)
      expect(post.raw).to include("caf\uFFFD")
      expect_reason(email(Subject: "[PATCH] Greet =?UTF-8?Q?caf=E9?= by name"), :charset)
    end

    it "offers one whose message alone is in another character set, as it arrived" do
      type = { Content_Type: "text/plain; charset=KOI8-R" }
      post = expect_taken(email(body: "\xC3\xC1\xCA\n".b + patch_body.b, **type))
      expect(patch_in(post).message).to start_with("цай\n")
    end

    it "offers one whose message alone is in another character set" do
      type = {
        Content_Type: "text/plain; charset=iso-8859-1",
        Content_Transfer_Encoding: "quoted-printable",
      }
      post = outcome(email(body: "Zo=EB\n#{patch_body.gsub("=", "=3D")}", **type))
      expect(patch_in(post).message).to start_with("Zoë\n")
    end

    it "says so when its 8-bit message isn't in the charset that it declares" do
      { "UTF-8" => :charset, "us-ascii" => :unreadable, nil => :charset }.each do |charset, problem|
        type = charset && { Content_Type: "text/plain; charset=#{charset}" }
        subject = "[PATCH] Greet them by name in #{charset}"
        post =
          expect_taken(email(body: "caf\xE9\n".b + patch_body.b, Subject: subject, **type.to_h))
        expect(reason_in(post)).to include(I18n.t("git_patches.problems.#{problem}"))
        expect(patch_in(post)).to be_nil
      end
    end

    # As Admin::EmailController#handle_mail hands it to the receiver.
    {
      "KOI8-R" => ["", "+\xC3\xC1\xCA\n"],
      "KOI8-R message" => ["\xC3\xC1\xCA\n", ""],
      "iso-8859-1" => ["", "+caf\xE9\n"],
      "iso-8859-1 message" => ["caf\xE9\n", ""],
      "UTF-8" => ["", "+caf\xE9\n"],
      "UTF-8 of another" => ["", "+Zo\xC3\xAB caf\xE9\n"],
    }.each do |what, (message, line)|
      it "says so when Discourse converted its #{what} before it received it" do
        type = "text/plain; charset=#{what.split.first}"
        raw = email(body: message.b + patch_body.b + line.b, Content_Type: type)
        text = raw.dup.force_encoding("UTF-8").encode("UTF-8", "ISO-8859-1")
        post = expect_taken(text, source: :handle_mail)
        expect(reason_in(post)).to include(I18n.t("git_patches.problems.converted"))
        expect(patch_in(post)).to be_nil
      end
    end

    it "says so when its message has a control character, which the post doesn't have" do
      post = expect_reason(email(body: "Why\e[8m\n#{patch_body}"), :characters)
      expect(post.raw).to include("Why\uFFFD[8m")
    end

    it "says so when its author has no address" do
      expect_reason(email(body: "From: Ada\n\n#{patch_body}"), :author)
    end

    it "says so when Git reads no one patch in it" do
      line = "From ada@example.com Mon Sep 17 00:00:00 2001\n"
      post = expect_reason("#{line}#{email}#{line}#{email}", :unreadable)
      expect(post.raw).to include("A greeting reads warmer with a name in it.")
    end

    it "says so when Git reads something else in its file" do
      first = "Content-Transfer-Encoding: base64\n\n#{["Why\n--"].pack("m")}"
      body = "--b\nContent-Type: text/html\n#{first}--b\n\n-\nMore\n#{patch_body}--b--\n"
      expect_reason(email(body: body, Content_Type: "multipart/mixed; boundary=b"), :file)
    end

    describe "because Git doesn't work on the server" do
      def with_git(script)
        path = ENV["PATH"]
        Dir.mktmpdir do |bin|
          File.write(File.join(bin, "git"), "#!/bin/sh\n#{script}\n", perm: 0o755) if script
          ENV["PATH"] = bin
          yield
        end
      ensure
        ENV["PATH"] = path
      end

      {
        "is missing" => nil,
        "fails" => "exit 128",
        "crashes" => "kill -SEGV $$",
        "hangs" => "while :; do :; done",
        "writes without end" => "while :; do echo x; done",
      }.each do |what, script|
        it "says so to its reader, and to the admin, when Git #{what}" do
          allow(Discourse).to receive(:warn_exception)
          stub_const(GitPatches::GitProgram, :SECONDS, 1) do
            stub_const(GitPatches::GitProgram, :BYTES, 100_000) do
              post = with_git(script) { expect_reason(email, :git) }
              expect(post.raw).to include("A greeting reads warmer with a name in it.")
            end
          end
          expect(Discourse).to have_received(:warn_exception).with(
            an_instance_of(GitPatches::GitProgram::Failed),
            message: "Failed to read an email as a patch",
          )
        end
      end

      it "posts an email that has no patch" do
        with_git("exit 128") { expect_taken(email(body: "Hello everyone, how are you?\n")) }
      end
    end

    it "says so for a commit with no message but its subject, which Discourse would refuse" do
      body = "---\n#{patch_body.partition("---\n").last}"
      raw = email(body: body, Date: "Tue, 3 Nov 2026 10:00:00 +0000 (\e)")
      expect(outcome(with_own_id(raw), plugin: false)).to eq(Email::Receiver::NoBodyDetectedError)
      post = outcome(raw)
      expect(reason_in(post)).to include(I18n.t("git_patches.problems.characters"))
    end

    it "keeps nothing of the patch but the reason" do
      post = expect_reason(email(body: "Why\e[8m\n#{patch_body}"), :characters)
      expect(Post.find(post.id).custom_fields["git_patch"]).to eq("problem" => "characters")
    end

    it "says so in the forum's language, as an admin words it, and not with the plugin off" do
      post = expect_reason(email(body: "Why\e[8m\n#{patch_body}"), :characters)
      TranslationOverride.upsert!("en", "git_patches.not_offered", "No: <b>%{reason}</b>")
      I18n.with_locale(:de) { post.rebake! }
      expect(reason_in(post)).to start_with("No: <b>its message")
      SiteSetting.git_patches_enabled = false
      expect(reason_in(post)).to be_nil
    end
  end

  describe "with changes that aren't text" do
    def shown_in(post)
      Nokogiri::HTML5.fragment(post.reload.cooked).at_css("code.lang-diff").text
    end

    def kept_of(post) = PostCustomField.find_by(post_id: post.id, name: "git_patch").value

    def encoded(body, charset: "utf-8")
      type = { Content_Type: "text/plain; charset=#{charset}" }
      email(body: [body.b].pack("m"), Content_Transfer_Encoding: "base64", **type)
    end

    def trust_the_sender
      options = { trust_level: TrustLevel[4], refresh_auto_groups: true }
      Fabricate(:user, email: "ada@example.com", **options)
    end

    {
      "Latin-1" => ["+caf\xE9\n", "+caf\uFFFD\n"],
      "Shift_JIS" => ["+\x92\x83 \x83\\\n", nil],
      "both U+FFFD and Latin-1" => ["+ok \u{FFFD} bad \xFF\n", "+ok \u{FFFD} bad \u{FFFD}\n"],
      "a NUL" => ["+a\0b\n", "+a␀b\n"],
      "UTF-16" => ["+\xFF\xFEa\0\n", "+\uFFFD\uFFFDa␀\n"],
      "every byte" => ["+#{(0..255).map(&:chr).join.delete("\n")}\n", nil],
    }.each do |what, (line, shown)|
      it "is offered with #{what} in its diff, which the page shows as text" do
        post = expect_taken(encoded("#{patch_body}#{line}"))
        expect(patch_in(post).changes).to end_with(line.b)
        expect(shown_in(post)).to end_with(shown) if shown
        expect(JSON.parse(kept_of(post))).to have_key("changes_base64").and exclude("changes")
        expect(GitPatches::PatchFile.new(patch_in(post)).to_s).to be_ascii_only
      end
    end

    %w[8bit quoted-printable].each do |encoding|
      it "is offered in #{encoding}, labeled rightly, with its message in UTF-8" do
        type = {
          Content_Type: "text/plain; charset=iso-8859-1",
          Content_Transfer_Encoding: encoding,
        }
        body = "Zo\xEB\n".b + patch_body.b + "+Zo\xEB\n".b
        body = [body].pack("M") unless encoding == "8bit"
        post = expect_taken(email(body: body, **type))
        expect(patch_in(post).message).to start_with("Zoë\n")
        expect(patch_in(post).changes).to end_with("+Zo\xEB\n".b)
      end
    end

    it "is offered in an email with no type, and with a type that isn't its own" do
      [nil, "us-ascii", "KOI8-R"].each do |charset|
        type = charset && { Content_Type: "text/plain; charset=#{charset}" }
        subject = "[PATCH] Greet them by name in #{charset}"
        post = expect_taken(email(body: "#{patch_body}+caf\xE9\n".b, Subject: subject, **type.to_h))
        expect(patch_in(post).changes).to end_with("+caf\xE9\n".b)
      end
    end

    it "is kept as text when it is UTF-8 with any other character, and comes back the same" do
      line = "+\u0001\u007F\u0085\u2028\uFEFF\uFFFE\uFFFF\u{1F600}<>&\\u0000\"\r\n"
      post = expect_taken(encoded("#{patch_body}#{line}"))
      expect(JSON.parse(kept_of(post))["changes"]).to end_with(line)
      expect(patch_in(post).changes).to end_with(line.b)
    end

    it "is found by what the database can read of it" do
      post = expect_taken(encoded("#{patch_body}+\0\n"))
      expect(GitPatches::SavedPatch.fields_with_problem(:git)).to be_empty
      expect(GitPatches::SavedPatch.each_post.map(&:id)).to eq([post.id])
    end

    # Discourse takes many seconds to receive an email of this size, and gives an
    # example 45 in CI, so each time that it receives one is an example of its own.
    describe "at the size that it is kept in" do
      # The lines of 100 bytes whose Base64 is as long as what Discourse keeps.
      let(:lines_that_fill) { GitPatches::SavedPatch::LIMIT * 3 / 4 / 100 }

      def with_lines(count) = encoded(patch_body.b + "+#{"\xFF" * 98}\n".b * count)

      it "is an email that Discourse takes without the plugin" do
        expect_post(with_lines(lines_that_fill), plugin: false)
      end

      it "is offered when it is just under" do
        count = lines_that_fill - 10
        post = expect_post(with_lines(count))
        expect(patch_in(post).changes.bytesize).to be > count * 100
      end

      it "isn't offered when it is just over" do
        post = expect_post(with_lines(lines_that_fill))
        expect(GitPatches::SavedPatch.problem_of(post)).to eq("size")
      end
    end

    def with_attached(type, bytes)
      parts = <<~PARTS
        --b
        Content-Type: text/plain; charset=UTF-8

        #{patch_body}
        --b
        Content-Type: #{type}; name=x
        Content-Disposition: attachment; filename=x
        Content-Transfer-Encoding: base64

        #{Base64.encode64(bytes)}
        --b--
      PARTS
      email(body: parts, MIME_Version: "1.0", Content_Type: "multipart/mixed; boundary=b")
    end

    it "is offered with an image attached, of which the page shows nothing as text" do
      trust_the_sender
      post = outcome(with_attached("image/png", file_from_fixtures("logo.png").read))
      expect(patch_in(post).changes).to include("\x89PNG".b)
      expect(shown_in(post)).to eq("#{patch_body.partition("---\n").last}\n")
    end

    it "is offered with a signature attached" do
      trust_the_sender
      post = outcome(with_attached("application/pgp-signature", "-----BEGIN PGP SIGNATURE-----\n"))
      expect(shown_in(post)).to end_with("-----BEGIN PGP SIGNATURE-----\n\n")
    end
  end

  it "shows what Git applies, from a line in the message on, and nothing of it as the message" do
    change = "--- /dev/null\n+++ b/evil\n@@ -0,0 +1 @@\n+evil\n"
    post = expect_taken(email(body: "Why\n#{change}\n#{patch_body}"))
    expect(patch_in(post).message).to eq("Why\n")
    expect(post.raw).to include("Why").and exclude("evil", "A greeting")
    shown = Nokogiri::HTML5.fragment(post.reload.cooked).at_css("code.lang-diff").text
    expect(shown).to eq("#{change}\n#{patch_body}")
  end

  it "takes a file with control characters, and shows them as symbols" do
    raw =
      email(body: ["#{patch_body}+\e[31m\a\r.\n"].pack("m"), Content_Transfer_Encoding: "base64")
    post = expect_taken(raw)
    expect(patch_in(post).changes).to end_with("+\e[31m\a\r.\n")
    shown = Nokogiri::HTML5.fragment(post.reload.cooked).at_css("code.lang-diff").text
    expect(shown).to end_with("+␛[31m␇␍.\n")
  end

  {
    "Ivo Quill Jr. <ivo@example.com>" => "Ivo Quill Jr.",
    'Ivo "Ink" Quill <ivo@example.com>' => "Ivo Ink Quill",
    "ivo@example.com (=?UTF-8?Q?=C5=BBaneta?=)" => "Żaneta",
    "=?UTF-8?Q?=C5=BBaneta?=\n =?UTF-8?Q?_Quill?= <ivo@example.com>" => "Żaneta Quill",
    "Ivo <ivo@example.com> (he/him)" => "Ivo (he/him)",
  }.each do |from, name|
    it "credits #{name} from a header of #{from.inspect}, as git am does" do
      author = GitPatches::MailReader.patch(email(From: from)).author
      expect([author.name, author.address]).to eq([name, "ivo@example.com"])
    end
  end

  it "takes a patch whose date is folded, or that has none" do
    folded = email(Date: "Tue, 3 Nov 2026\n 10:00:00 +0000")
    expect(GitPatches::MailReader.patch(folded).date).to eq("Tue, 3 Nov 2026 10:00:00 +0000")
    expect(GitPatches::MailReader.patch(email(Date: nil)).date).to eq("")
  end

  it "takes the author of a patch with no sender from its body, and needs one" do
    body = "From: Ivo Quill <ivo@example.com>\n\n#{patch_body}"
    expect(GitPatches::MailReader.patch(email(From: nil, body: body)).author.name).to eq(
      "Ivo Quill",
    )
    expect(GitPatches::MailReader.read(email(From: nil)).problem).to eq(:author)
  end

  it "takes no patch, and as long as Discourse does, for 3,000 parts inside each other" do
    boundaries = (1..3_000).map { |n| "b#{n}" }
    nested =
      boundaries
        .each_cons(2)
        .map { |outer, inner| "--#{outer}\nContent-Type: multipart/mixed; boundary=#{inner}\n\n" }
        .join
    type = { MIME_Version: "1.0", Content_Type: "multipart/mixed; boundary=b1" }
    expect_refused_alike(email(body: "#{nested}--b3000\n\n#{patch_body}", **type))
  end

  it "takes a patch with no subject" do
    expect(GitPatches::MailReader.patch(email(Subject: nil))&.summary).to eq("")
  end

  describe "in its size and shape" do
    it "takes 10,000 continued lines in an in-body header" do
      expect_taken(email(body: "Subject: a\n#{" b\n" * 10_000}\n#{patch_body}"))
    end

    it "takes 100,000 in-body headers" do
      expect_taken(email(body: "#{"From: Eve <eve@example.com>\n" * 100_000}\n#{patch_body}"))
    end

    it "takes 100,000 pipes on a line that could be a diffstat" do
      expect_taken(email(body: patch_body.sub("\n---\n") { "\n---\n #{"| " * 100_000}x\n" }))
    end

    it "takes a run of 100,000 backticks" do
      post = expect_taken(email(body: "#{patch_body}+#{"`" * 100_000}\n"))
      expect(Nokogiri::HTML5.fragment(post.cooked).css("pre code").size).to eq(2)
    end

    it "takes 1,000 separators and diffstats before a diff" do
      expect_taken(email(body: "a\n#{"---\n a | 1 +\n" * 1_000}\n#{patch_body}"))
    end

    it "takes a patch of 1 MB whole, and shows no part of its diff" do
      post = expect_taken(email(body: "#{patch_body}#{"+#{"a" * 98}\n" * 10_000}"))
      expect(patch_in(post).shown_diff.length).to be > 1_000_000
      expect(post.cooked).not_to include("aaaa")
      expect(post.cooked.length).to be < 1_000
    end

    it "takes a patch of 9 MB" do
      post = expect_taken(email(body: "#{patch_body}#{"+#{"a" * 98}\n" * 90_000}"))
      expect(patch_in(post).shown_diff.length).to be > 8_900_000
    end

    it "says that a patch is longer than Discourse can keep" do
      post = expect_taken(email(body: "#{patch_body}#{"+#{"a" * 98}\n" * 101_000}"))
      expect(patch_in(post)).to be_nil
      expect(post.cooked).to include(I18n.t("git_patches.problems.size"))
    end

    %w[From Subject].each do |name|
      it "takes no longer to read a #{name}: with 30,000 encoded words in it" do
        slow = "#{"=?UTF-8?q?a?= " * 30_000}<ada@example.com>"
        emailed = Timeout.timeout(5) { GitPatches::MailReader.read(email(name.to_sym => slow)) }
        expect(emailed).not_to be_nil
      end
    end

    it "offers a patch with a subject of 100,000 characters" do
      post = expect_taken(email(body: "Subject: #{"a" * 100_000}\n\n#{patch_body}"))
      expect(patch_in(post).summary).to eq("a" * 100_000)
    end

    it "shows a diff of 149,000 characters whole" do
      post = outcome(email(body: "#{patch_body}#{"+#{"a" * 79}\n" * 1_835}"))
      shown = Nokogiri::HTML5.fragment(post.cooked).at_css("code.lang-diff").text
      expect(shown).to eq(patch_in(post).shown_diff)
      expect(shown.length).to be_between(148_000, 150_000)
    end

    it "reads no email to cook a post, or to serve its patch" do
      post = outcome(email)
      allow(Mail).to receive(:new).and_call_original
      allow(Process).to receive(:spawn).and_call_original
      post.rebake!
      expect(patch_in(post)).not_to be_nil
      expect(Mail).not_to have_received(:new)
      expect(Process).not_to have_received(:spawn)
    end
  end

  describe "with a secret in it that Discourse trims away" do
    fab!(:reply_key, :post_reply_key)
    fab!(:user)

    let(:unsubscribe_key) { UnsubscribeKey.create_key_for(user, UnsubscribeKey::ALL_TYPE) }
    let(:keys) { { unsubscribe: unsubscribe_key, reply: reply_key.reply_key } }

    # Keys as mail programs leave them in a quoted notification.
    {
      "in an unsubscribe link" => [:unsubscribe, "https://f.example/email/unsubscribe/%s"],
      "in a link in brackets" => [:unsubscribe, "<https://f.example/email/unsubscribe/%s>"],
      "in an Outlook SafeLink" => [
        :unsubscribe,
        "https://x.safelinks.protection.outlook.com/?url=https%%3A%%2F%%2Ff%%2Femail%%2Funsubscribe%%2F%s&data=05",
      ],
      "in a Proofpoint link" => [
        :unsubscribe,
        "https://urldefense.com/v2/url?u=https-3A__f_email_unsubscribe_%s&d=DwMF",
      ],
      "in a reply address" => [:reply, "replies+%s@f.example"],
      "in a mailto: link" => [:reply, "<mailto:replies%%2B%s%%40f.example>"],
      "with nothing around it" => [:reply, "%s"],
    }.each do |where, (kind, text)|
      ["> ", "| ", ""].each do |quote|
        it "publishes no key #{where}, quoted with #{quote.inspect}" do
          secret = keys[kind]
          middle = secret.size / 2
          [
            secret,
            secret.upcase,
            secret.dup.insert(middle, "\n#{quote}"),
            secret.dup.insert(middle, "\u200B"),
            "#{secret}\n#{quote}add",
          ].each_with_index do |written, index|
            line = "#{quote}#{format(text, written)}\n"
            [["Here it is.\n\n#{line}\n#{patch_body}"], [patch_body, line]].each do |body|
              subject = "[PATCH] Greet everyone by name #{index} #{body.size}"
              type = "text/plain; charset=UTF-8"
              post = outcome(email(body: body.join, Subject: subject, Content_Type: type))
              expect(patch_in(post)).to be_nil
            end
          end
        end
      end
    end

    {
      "Latin-1" => ->(key) { "caf\xE9 #{key} caf\xE9" },
      "Latin-1 with soft hyphens" => ->(key) { key.chars.each_slice(8).map(&:join).join("\xAD") },
      "UTF-16" => ->(key) { key.encode("UTF-16LE").b },
      "the other UTF-16" => ->(key) { key.encode("UTF-16BE").b },
      "UTF-32" => ->(key) { key.encode("UTF-32LE").b },
      "text with a NUL" => ->(key) { "\0#{key}\xFF" },
    }.each do |what, written|
      it "publishes no key in #{what}" do
        keys.each_value do |key|
          body = "#{patch_body}+".b + written.call(key).b + "\n".b
          type = { Content_Type: "text/plain; charset=UTF-8", Content_Transfer_Encoding: "base64" }
          subject = "[PATCH] Greet everyone by name #{key.size}"
          post = outcome(email(body: [body].pack("m"), Subject: subject, **type))
          expect(patch_in(post)).to be_nil
        end
      end
    end

    it "publishes no reply key in the author's address" do
      from = "From: Eve <replies+#{reply_key.reply_key}@f.example>\n\n"
      expect(patch_in(outcome(email(body: from + patch_body)))).to be_nil
    end

    it "still takes a patch with hashes in it that are no one's keys" do
      hashes = (1..500).map { |n| "+#{Digest::SHA256.hexdigest(n.to_s)}\n" }.join
      SiteSetting.max_post_length = 150_000
      post = outcome(email(body: patch_body + hashes))
      expect(patch_in(post)).not_to be_nil
    end

    it "takes a patch with as many places that a key could start as the limit, and no more" do
      hashes = (1..3).map { |n| "+#{Digest::SHA256.hexdigest(n.to_s)}\n" }.join
      raw = email(body: patch_body + hashes)
      stub_const(GitPatches::ForumSecrets, :LIMIT, 99) do
        expect(patch_in(outcome(raw))).not_to be_nil
      end
      stub_const(GitPatches::ForumSecrets, :LIMIT, 98) do
        expect(patch_in(outcome(with_own_id(raw).sub("by name", "twice")))).to be_nil
      end
    end

    [
      "a" * 9_000_000,
      "#{"a" * 98}\n+" * 90_000,
      Random.new(1).bytes(4_500_000).unpack1("H*"),
    ].each do |digits|
      it "looks for keys in 9 MB of digits, such as #{digits[0, 12]}, in less than 5 seconds" do
        emailed = GitPatches::MailReader.read(email(body: "#{patch_body}+#{digits}\n"))
        started = Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID)
        GitPatches::ForumSecrets.in?(emailed.patch)
        expect(Process.clock_gettime(Process::CLOCK_PROCESS_CPUTIME_ID) - started).to be < 5
      end
    end

    it "publishes no key that is the last of more than it looks for at once" do
      hashes = (1..3).map { |n| "+#{Digest::SHA256.hexdigest(n.to_s)}\n" }.join
      stub_const(GitPatches::ForumSecrets, :BATCH, 10) do
        post = outcome(email(body: "#{patch_body}#{hashes}> #{reply_key.reply_key}\n"))
        expect(patch_in(post)).to be_nil
      end
    end

    it "takes a patch of as many digits as a post can have" do
      SiteSetting.max_post_length = 150_000
      expect_taken(email(body: "#{patch_body}+#{"a1" * 70_000}\n"))
    end
  end

  describe "that hides what it changes" do
    def trust_the_sender
      options = { trust_level: TrustLevel[4], refresh_auto_groups: true }
      Fabricate(:user, email: "ada@example.com", **options)
    end

    def with_text(body)
      parts = <<~PARTS
        --b
        Content-Type: text/plain; charset=UTF-8

        #{body}
        --b
        Content-Type: text/plain; name=x.txt
        Content-ID: <a@x>
        Content-Disposition: attachment; filename=x.txt

        Notes
        --b--
      PARTS
      email(body: parts, MIME_Version: "1.0", Content_Type: "multipart/mixed; boundary=b")
    end

    ["+[image: x]\n", "+x cid:a@x y\n"].each do |text|
      it "keeps its patch whole with a file attached, and #{text.chomp} in its diff" do
        trust_the_sender
        post = outcome(with_text("#{patch_body}#{text}"))
        expect(patch_in(post).shown_diff).to end_with("#{text}\nNotes\n\n")
        expect(Nokogiri::HTML5.fragment(post.cooked).at_css("code.lang-diff").text).to eq(
          patch_in(post).shown_diff,
        )
      end
    end

    ["[PATCH] Greet people [image: x", "[PATCH] Greet cid:a@x people"].each do |subject|
      it "keeps its patch whole with a file attached, from a subject of #{subject}" do
        trust_the_sender
        post =
          outcome(with_text("#{patch_body}+x]\n").sub(/^Subject: .*$/) { "Subject: #{subject}" })
        expect(patch_in(post).subject).to eq(subject)
        expect(post.cooked.scan("lang-diff").size).to eq(1)
      end
    end

    it "keeps spaces and line separators that Discourse changes in a post's text" do
      ["\u2028", "\u00A0", "\u3000"].each_with_index do |space, index|
        type = "text/plain; charset=UTF-8"
        body = "#{patch_body}+// x#{space}evil();\n"
        subject = "[PATCH] Greet everyone number #{index}"
        post = outcome(email(body: body, Content_Type: type, Subject: subject))
        expect(patch_in(post).shown_diff).to include("x#{space}evil")
      end
    end

    it "fetches no URL, notifies no one, and makes no markup that its diff or its author names" do
      trust_the_sender
      reviewer = Fabricate(:user, username: "reviewer")
      text = "+@reviewer #general :smile: [b]x[/b] *y* <img src=x> https://example.com/onebox\n"
      from = "Ada *Ada* #general :smile: https://example.com/a <ada@example.com>"
      post = outcome(email(body: "From: #{from}\n\n#{patch_body}#{text}https://example.com/b\n"))
      expect(patch_in(post).shown_diff).to include(text)
      made = Nokogiri::HTML5.fragment(post.reload.cooked)
      made.css("p.git-patches-apply").remove
      expect(made.css("a, img, b, em, .mention, .hashtag-raw, .hashtag-cooked").to_a).to eq([])
      expect(Notification.where(user: reviewer)).to be_empty
      expect(a_request(:any, /example\.com/)).not_to have_been_made
    end

    it "shows the direction-changing characters in a diff" do
      post = expect_taken(email(body: "#{patch_body}+a\u202Eb\u2066\n"))
      expect(Nokogiri::HTML5.fragment(post.cooked).css("pre code").last.text).to include(
        "<U+202E>",
        "<U+2066>",
      )
    end
  end
end
