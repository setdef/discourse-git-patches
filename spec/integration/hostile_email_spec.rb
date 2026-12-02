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

  # The post an email makes, or the error Discourse refuses it with.
  def outcome(raw, plugin: true, source: :pop3_poll)
    SiteSetting.git_patches_enabled = plugin
    Timeout.timeout(20) { Email::Receiver.new(raw, source: source).process! }
  rescue Timeout::Error
    raise
  rescue StandardError => e
    e.class
  end

  def patch_in(post) = GitPatches::SavedPatch.of(Post.find(post.id))

  def with_own_id(raw) =
    raw.sub(/^Message-ID: .*$/, "Message-ID: <#{SecureRandom.hex}@example.com>")

  def expect_taken(raw, **options)
    expect(outcome(with_own_id(raw), plugin: false, **options)).to be_a(Post)
    outcome(raw, **options).tap { |post| expect(post).to be_a(Post) }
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
      expect_taken(email(body: patch_body.sub("\n---\n", "\n---\n #{"| " * 100_000}x\n")))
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
        post = outcome(with_text("#{patch_body}+x]\n").sub(/^Subject: .*$/, "Subject: #{subject}"))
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
