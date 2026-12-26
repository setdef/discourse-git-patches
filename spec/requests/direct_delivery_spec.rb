# frozen_string_literal: true

require_relative "../lib/git_mailinfo"
require_relative "../lib/unlike_utf8"

# An email as a mail server delivers it to the forum, and as Discourse queues it.
RSpec.describe "An email by direct delivery" do
  fab!(:admin)
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  let(:key) { Fabricate(:api_key).key }
  let(:honest) { email("+Zoë wrote this") }
  let(:latin) { email("+caf\xE9") }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_later!
  end

  def email(line, id: SecureRandom.hex, subject: "[PATCH] Greet everyone by name", headers: "")
    <<~EMAIL.b.sub("LINE".b) { line.b }
      From: Ada Example <ada@example.com>
      To: patches@example.com
      Date: Tue, 3 Nov 2026 10:00:00 +0000
      Subject: #{subject}
      Message-ID: <#{id}@example.com>
      MIME-Version: 1.0
      Content-Type: text/plain; charset=UTF-8
      Content-Transfer-Encoding: 8bit
      #{headers}
      A greeting reads warmer with a name in it.
      ---
       a.txt | 1 +
       1 file changed, 1 insertion(+)

      diff --git a/a.txt b/a.txt
      new file mode 100644
      --- /dev/null
      +++ b/a.txt
      @@ -0,0 +1 @@
      LINE
      -- 
      2.54.0

    EMAIL
  end

  def deliver(params)
    post "/admin/email/handle_mail.json",
         params: params,
         headers: {
           "HTTP_API_KEY" => key,
           "HTTP_API_USERNAME" => admin.username,
         }
    [response.status, response.body]
  end

  def send_email(raw) = deliver(email_encoded: [raw].pack("m0"))

  # Where the plugin keeps what it remembers.
  def memory = "git_patches_delivered_emails"

  def delivered = GitPatches::DeliveredEmails.new(Discourse.redis)

  def queued = Jobs::ProcessEmail.jobs.map { |job| job["args"].first }

  # The post that the jobs which wait make, as Sidekiq runs them.
  def work_off
    waiting = Jobs::ProcessEmail.jobs.dup
    Jobs::ProcessEmail.jobs.clear
    waiting.each { |job| Jobs::ProcessEmail.new.perform(job["args"].first) }
    Post.where(via_email: true).last
  end

  def patch_in(post) = GitPatches::SavedPatch.of(post)

  def expect_offered(post, raw)
    expect(GitPatches::SavedPatch.problem_of(post)).to be_nil
    expect(patch_in(post)).not_to be_nil
    file = GitPatches::PatchFile.new(patch_in(post)).to_s
    expect(GitMailinfo.read(file)).to eq(GitMailinfo.read(raw))
    expect(UnlikeUTF8.same_commit?(raw, file)).to be(true)
  end

  def expect_refused(post)
    expect(patch_in(post)).to be_nil
    expect(GitPatches::SavedPatch.problem_of(post)).to eq("converted")
    reason = Nokogiri::HTML5.fragment(post.cooked).at_css("p.git-patches-problem").text
    expect(reason).to include(
      "Discourse may have changed characters in it on arrival",
      "git send-email --transfer-encoding=quoted-printable",
    )
    expect(post.cooked).not_to include("lang-diff")
    expect(post.raw).to include("A greeting reads warmer")
  end

  ["+Zoë wrote this", "+One — two", "+“Zoë” — 5 €", "+茶", "+plain"].each do |line|
    it "has its patch offered when it is UTF-8, such as #{line}" do
      raw = email(line)
      expect(send_email(raw).first).to eq(200)
      expect_offered(work_off, raw)
    end
  end

  # The examples are made from it, and read it.
  def self.every_byte = (0..255).map(&:chr).join.delete("\0\r\n")

  let(:every_byte) { self.class.every_byte }

  ["+caf\xE9", "+Zo\xC3\xAB caf\xE9", "+\x97 \x80", "+#{every_byte}"].each do |line|
    it "has its patch offered when Discourse converts it, such as #{line.inspect[0, 30]}" do
      raw = email(line)
      expect(send_email(raw).first).to eq(200)
      expect(queued.first["mail"]).to be_valid_encoding
      expect_offered(work_off, raw)
    end
  end

  UnlikeUTF8.emails.each do |what, raw|
    it "has its patch offered, which git am makes the same commit of, when it is in #{what}" do
      send_email(raw)
      expect_offered(work_off, raw)
    end
  end

  it "has its patch offered when only its message, or only its diff, isn't UTF-8" do
    raws = [
      UnlikeUTF8.email("caf\u00E9", "ISO-8859-1", message: "caf\xE9", id: "one"),
      UnlikeUTF8.email("caf\xE9", "UTF-8", message: "caf\u00E9", id: "two"),
    ]
    raws.each do |raw|
      send_email(raw)
      expect_offered(work_off, raw)
    end
  end

  it "has its patch offered when its file is in Latin-1 and has CRLF line endings" do
    body = email("+caf\xE9\r").partition("\n\n").last
    raw = email("").sub("8bit", "base64").sub(/\n\n.*/m) { "\n\n#{[body].pack("m")}" }
    send_email(raw)
    post = work_off
    expect_offered(post, raw)
    expect(patch_in(post).changes).to include("+caf\xE9\r\n".b)
  end

  it "is converted as the plugin takes it to be, whatever bytes it has" do
    random = Random.new(1)
    raws = 200.times.map { email(random.bytes(60).delete("\0\r\n")) } << email("+#{every_byte}")
    raws.each do |raw|
      send_email(raw)
      text = queued.last["mail"]
      expect(GitPatches::Conversion.text_of(raw)).to eq(text)
      expect(delivered.bytes_of(text).b).to eq(raw)
    end
  end

  describe "that Discourse queues as it arrived" do
    it "is remembered" do
      send_email(honest)
      expect(delivered.bytes_of(queued.first["mail"])).to eq(honest.dup.force_encoding("UTF-8"))
    end

    it "isn't remembered when no conversion could have made it" do
      ["+plain", "+茶 Zoë"].each { |line| send_email(email(line)) }
      expect(Discourse.redis.exists?(memory)).to be(false)
    end

    it "isn't remembered while the plugin is off, so its patch isn't offered once it is on" do
      SiteSetting.git_patches_enabled = false
      send_email(honest)
      SiteSetting.git_patches_enabled = true
      expect_refused(work_off)
      expect(Discourse.redis.exists?(memory)).to be(false)
    end

    it "isn't remembered from the parameter that has text in place of bytes" do
      allow(Discourse).to receive(:warn_exception)
      expect(deliver(email: honest.force_encoding("UTF-8")).first).to eq(200)
      expect(queued.first["mail"]).to eq(honest.force_encoding("UTF-8"))
      expect_refused(work_off)
      expect(Discourse).not_to have_received(:warn_exception)
    end

    it "isn't remembered when nobody who may deliver email sends it" do
      post "/admin/email/handle_mail.json", params: { email_encoded: [honest].pack("m0") }
      expect(response.status).not_to eq(200)
      expect(delivered.bytes_of(honest)).to be_nil
    end

    it "has no patch offered once it is forgotten" do
      send_email(honest)
      Discourse.redis.del(memory)
      expect_refused(work_off)
    end

    it "is remembered until enough others are" do
      stub_const(GitPatches::DeliveredEmails, :LIMIT, 2) do
        raws = 3.times.map { |number| email("+Zoë", subject: "[PATCH] Greet #{number} of them") }
        raws.each { |raw| send_email(raw) }
        expect(raws.map { |raw| delivered.bytes_of(raw) }).to eq([nil, *raws.drop(1)])
        expect(Discourse.redis.ttl(memory)).to be_between(1, 3.days.to_i)
      end
    end

    it "has no patch offered, and the admin told, when what is remembered can't be read" do
      send_email(honest)
      allow(Discourse).to receive(:warn_exception)
      redis = instance_double(DiscourseRedis)
      allow(redis).to receive(:zrank).and_raise(Redis::CannotConnectError)
      allow(GitPatches::DeliveredEmails).to receive(:new).and_wrap_original do |original, _redis|
        original.call(redis)
      end
      expect_refused(work_off)
      expect(Discourse).to have_received(:warn_exception).with(
        an_instance_of(GitPatches::DeliveredEmails::Failed),
        message: "Failed to read an email as a patch",
      )
    end
  end

  describe "that Discourse converts" do
    it "is kept nowhere, but for a digest of it, how it arrived, and when" do
      keys = -> { Discourse.redis.without_namespace.keys("*") }
      before = keys.call
      send_email(latin)
      expect(keys.call - before).to contain_exactly(end_with(memory))
      kept = Discourse.redis.zrange(memory, 0, -1)
      expect(kept).to contain_exactly("#{Digest::SHA256.hexdigest(queued.first["mail"])} converted")
    end

    it "has no patch offered once it is forgotten" do
      send_email(latin)
      Discourse.redis.del(memory)
      expect_refused(work_off)
    end

    it "has no patch offered when it arrived while the plugin was off" do
      SiteSetting.git_patches_enabled = false
      send_email(latin)
      SiteSetting.git_patches_enabled = true
      expect_refused(work_off)
    end

    it "has no patch offered when Discourse converts it otherwise than the plugin knows" do
      send_email(latin)
      other = queued.first["mail"].sub("caf\u00E9", "caf\u00E8")
      Jobs::ProcessEmail.jobs.first["args"].first["mail"] = other
      expect_refused(work_off)
    end

    it "has the patch of an email with its headers alone in Latin-1 refused for its author" do
      raw = latin.sub("Ada") { "Ad\xE9".b }
      send_email(raw)
      expect(GitPatches::SavedPatch.problem_of(work_off)).to eq("charset")
    end
  end

  describe "that claims to have arrived otherwise than it did" do
    it "has the patch offered that arrived, whatever its headers say" do
      claims = "X-Git-Patches-Unconverted: yes\nX-Source: pop3_poll\n"
      raw = email("+caf\xE9", headers: claims)
      send_email(raw)
      expect_offered(work_off, raw)
    end

    it "has the patch offered that arrived, whatever it is delivered with" do
      claims = { source: "pop3_poll", unconverted: true, mail: email("+caf\u00E9") }
      deliver(email_encoded: [latin].pack("m0"), **claims)
      expect_offered(work_off, latin)
    end

    it "isn't taken for the one that it has the digest of in it" do
      digest = Digest::SHA256.hexdigest(GitPatches::Conversion.text_of(latin))
      send_email(email("+plain #{digest} converted"))
      expect(delivered.bytes_of(GitPatches::Conversion.text_of(latin))).to be_nil
    end
  end

  describe "that Discourse has to try twice" do
    # Before Discourse counts the email as received, after which it makes no post of it.
    def limit_rate_once
      tries = 0
      allow(Email::Validator).to receive(:ensure_valid!).and_wrap_original do |original, mail|
        raise RateLimiter::LimitExceeded.new(60) if (tries += 1) == 1
        original.call(mail)
      end
    end

    it "is as it was, after a rate limit" do
      limit_rate_once
      send_email(honest)
      expect(work_off).to be_nil
      expect(queued.map { |args| args.except("current_site_id") }).to eq(
        [{ "mail" => honest.dup.force_encoding("UTF-8"), "source" => "handle_mail" }],
      )
      expect_offered(work_off, honest)
    end

    it "is as it was before Discourse converted it, after a rate limit" do
      limit_rate_once
      send_email(latin)
      expect(work_off).to be_nil
      expect_offered(work_off, latin)
    end

    it "is as it was, after a job that failed" do
      send_email(honest)
      job = Jobs::ProcessEmail.jobs.first
      allow(Email::Processor).to receive(:process!).and_raise(Redis::TimeoutError)
      expect { work_off }.to raise_error(StandardError)
      allow(Email::Processor).to receive(:process!).and_call_original
      Jobs::ProcessEmail.new.perform(job["args"].first)
      expect_offered(Post.where(via_email: true).last, honest)
    end
  end

  describe "with another at once" do
    it "is judged by itself" do
      same = "[PATCH] Greet everybody by name"
      honest_one = email("+caf\u00E9", subject: same)
      converted_one = email("+caf\xE9", subject: "#{same} again")
      [honest_one, converted_one].each { |raw| send_email(raw) }
      Jobs::ProcessEmail.jobs.reverse!
      work_off
      converted, honest = Post.where(via_email: true).order(:id).to_a
      expect_offered(converted, converted_one)
      expect_offered(honest, honest_one)
    end

    it "is one post with no patch offered, where Discourse makes the same of both" do
      raws = ["+caf\u00E9", "+caf\xE9"].map { |line| email(line, id: "one") }
      raws.each { |raw| send_email(raw) }
      expect(queued.map { |args| args["mail"] }.uniq.size).to eq(1)
      expect_refused(work_off)
      expect(Post.where(via_email: true).count).to eq(1)
    end

    it "is one post, of the first, where Discourse makes the same of one that comes later" do
      raws = ["+caf\xE9", "+caf\u00E9"].map { |line| email(line, id: "one") }
      send_email(raws.first)
      post = work_off
      send_email(raws.last)
      expect(work_off).to eq(post)
      expect_offered(post, raws.first)
    end
  end

  describe "with an answer that is the same with the plugin off" do
    def answers(params)
      [true, false].map do |on|
        SiteSetting.git_patches_enabled = on
        Jobs::ProcessEmail.jobs.clear
        [deliver(params), queued.map { |job| job.except("current_site_id") }]
      end
    end

    it "is taken the same" do
      [honest, latin].each do |raw|
        on, off = answers(email_encoded: [raw].pack("m0"))
        expect(on).to eq(off)
        expect(on.last.size).to eq(1)
      end
    end

    it "is refused the same, when it is none" do
      [{}, { email_encoded: "" }].each do |params|
        on, off = answers(params)
        expect(on).to eq(off)
        expect(on.first.first).to eq(400)
      end
    end

    it "fails the same, when it isn't encoded" do
      allow(Discourse).to receive(:warn_exception)
      ["?", { "a" => "b" }].each do |encoded|
        on, off = answers(email_encoded: encoded)
        expect([on, off].map { |(status, _body), jobs| [status, jobs] }).to eq([[500, []]] * 2)
      end
    end

    it "is taken when the plugin can't remember it" do
      allow(Discourse).to receive(:warn_exception)
      allow(GitPatches::DeliveredEmails).to receive(:new).and_raise(Redis::CannotConnectError)
      on, off = answers(email_encoded: [honest].pack("m0"))
      expect(on).to eq(off)
      expect(on.first.first).to eq(200)
      expect(Discourse).to have_received(:warn_exception).once.with(
        an_instance_of(Redis::CannotConnectError),
        message: "Failed to remember how an email arrived",
      )
    end
  end
end
