# frozen_string_literal: true

require "rake"
require_relative "../lib/fixture_email"

RSpec.describe GitPatches::Backfill do
  before { enable_current_plugin }

  def sent(fixture = :single) = GitPatches::MailReader.patch(FixtureEmail.raw(fixture))

  def diff_block = GitPatches::CodeBlock.new(sent.shown_diff, language: "diff").to_s

  def old_post(raw, raw_email: FixtureEmail.raw(:single), **options)
    Fabricate(:post, via_email: true, raw_email: raw_email, raw: raw, **options)
  end

  def save_all = described_class.new.each { |post, patch| described_class.new.save(post, patch) }

  def found = described_class.new.to_enum(:each).map { |post, _patch| post.id }

  def patch_in(post) = GitPatches::SavedPatch.of(Post.find(post.id))

  def diffs(post) = Nokogiri::HTML5.fragment(post.reload.cooked).css("code.lang-diff").map(&:text)

  {
    "v0.1.1" => "```text\nGreet by name\n```\n\n<p>Author: Ada Example</p>\n\n",
    "v0.1.0" => "Greet by name\n\nA greeting.\n\nAuthor: Ada Example\n\n",
  }.each do |version, message|
    it "saves the patch of a post that #{version} made, and takes the diff out of its text" do
      post = old_post("#{message}#{diff_block}\n\nApplied, thank you.")
      save_all
      expect(patch_in(post)).to eq(sent)
      expect(diffs(post)).to eq([sent.shown_diff])
      expect(post.raw).to start_with("#{message.lines.first}").and end_with("Applied, thank you.")
      expect(post.raw).not_to match(/Author:|diff --git/)
      expect([post.version, post.revisions.count]).to eq([1, 0])
    end
  end

  it "gives a post that v0.1.0 made the text of a new post, where Discourse shows the message as sent" do
    post = old_post("#{sent.commit_message}\n\nAuthor: Ada Example\n\n#{diff_block}".chomp)
    save_all
    expect(post.reload.raw).to eq("```text\n#{sent.commit_message}\n```")
    expect([post.version, post.revisions.count]).to eq([1, 0])
  end

  it "saves the patch of a post that Discourse trimmed, and leaves its text" do
    post = old_post("Signed-off-by: someone with a long name")
    save_all
    expect(diffs(post)).to eq([sent.shown_diff])
    expect(post.raw).to eq("Signed-off-by: someone with a long name")
  end

  it "leaves a diff that someone changed in the text" do
    raw = "Greet by name\n\n#{diff_block.sub("Hello", "Goodbye")}".chomp
    post = old_post(raw)
    save_all
    expect(post.reload.raw).to eq(raw)
    expect(patch_in(post)).to eq(sent)
  end

  it "leaves a sentence in a post of nothing but the diff" do
    post = old_post(diff_block)
    save_all
    expect(post.reload.raw).to eq("This patch was sent by email.")
  end

  it "takes the diff out wherever it is, and nothing else" do
    {
      diff_block.chomp => "This patch was sent by email.",
      "#{diff_block}\n\nApplied." => "Applied.",
      "Not\n\nby Author: Ada\n\n#{diff_block}" => "Not\n\nby Author: Ada",
      "Why\n\n#{diff_block}\n#{diff_block}" => "Why\n\n\n\n#{diff_block}".chomp,
      "Why\n\n#{diff_block.chomp}" => "Why",
      "Why\n\n#{diff_block.chomp}`" => "Why\n\n#{diff_block.chomp}`",
    }.each do |before, after|
      post = old_post("Something that was trimmed away")
      post.update_columns(raw: before)
      described_class.new.save(post, sent)
      expect(post.reload.raw).to eq(after)
    end
  end

  it "saves the patch of a post whose account is gone" do
    post = old_post("Something that was trimmed away")
    post.update_columns(user_id: nil)
    patch = sent
    described_class.new.save(Post.find(post.id), patch) if found.include?(post.id)
    expect(Post.find(post.id).custom_fields["git_patch"]["author_id"]).to be_nil
  end

  it "takes the diff out of a post with a word that the forum has blocked since" do
    post = old_post("Greet by name\n\n#{diff_block}")
    Fabricate(:watched_word, word: "greet", action: WatchedWord.actions[:block])
    save_all
    expect(post.reload.raw).to eq("Greet by name")
  end

  it "moves no topic up the list, even where another plugin has every edit do that" do
    post = old_post("Greet by name\n\n#{diff_block}")
    post.topic.update_columns(bumped_at: 1.day.ago)
    other = Plugin::Instance.new
    bump = proc { true }
    DiscoursePluginRegistry.register_modifier(other, :should_bump_topic, &bump)
    save_all
    expect(post.reload.raw).to eq("Greet by name")
    expect(post.topic.reload.bumped_at).to be < 1.hour.ago
  ensure
    DiscoursePluginRegistry.unregister_modifier(other, :should_bump_topic, &bump)
  end

  it "passes over a patch too large to keep" do
    old_post("Something that was trimmed away")
    size = GitPatches::SavedPatch.dump(sent).to_json.bytesize
    stub_const(GitPatches::SavedPatch, :LIMIT, size - 1) { expect(found).to be_empty }
    stub_const(GitPatches::SavedPatch, :LIMIT, size) { expect(found.size).to eq(1) }
  end

  it "does each post once" do
    old_post("Something that was trimmed away")
    expect(found.size).to eq(1)
    save_all
    expect(found).to be_empty
  end

  it "passes over posts with no patch to save" do
    forwarded =
      FixtureEmail
        .raw(:single)
        .sub("[PATCH]", "Fwd: [PATCH]")
        .sub(
          "\n\n",
          "\n\nSee this.\n\n---------- Forwarded message ----------\nFrom: Eve <eve@example.com>\n" \
            "Date: Tue, 3 Nov 2026 at 09:00\nSubject: [PATCH] Greet\nTo: ada@example.com\n\n",
        )
    key = Fabricate(:post_reply_key).reply_key
    [
      { raw_email: nil },
      { raw_email: "" },
      { raw_email: FixtureEmail.raw(:reply) },
      { raw_email: forwarded },
      { raw_email: "#{FixtureEmail.raw(:single)}\n> #{key}\n" },
      { raw_email: "Content-Transfer-Encoding: x-none\n\n---\n" },
      { raw_email: FixtureEmail.raw(:single), via_email: false },
      { raw_email: FixtureEmail.raw(:single), user_deleted: true },
      { raw_email: FixtureEmail.raw(:single), post_type: Post.types[:whisper] },
      { raw_email: FixtureEmail.raw(:single), deleted_at: Time.now },
    ].each { |change| old_post("Text of this post").update_columns(change) }
    expect(found).to be_empty
  end

  it "reports nothing of a post whose email has no patch, or that Discourse erased" do
    allow(Discourse).to receive(:warn_exception)
    [FixtureEmail.raw(:reply), nil].each do |raw_email|
      old_post("Text of this post").update_columns(raw_email: raw_email)
    end
    expect(found).to be_empty
    expect(Discourse).not_to have_received(:warn_exception)
  end

  it "reports the post whose email it can't read, and goes on" do
    post = old_post("Text of this post", raw_email: "Content-Transfer-Encoding: x-none\n\n---\n")
    other = old_post("Something that was trimmed away")
    allow(Discourse).to receive(:warn_exception)
    expect(found).to eq([other.id])
    expect(Discourse).to have_received(:warn_exception).with(
      an_instance_of(Mail::UnknownEncodingType),
      message: "Failed to read the email of post #{post.id} as a patch",
    )
  end

  it "reports each post that it can't read because Git doesn't work" do
    post = old_post("Something that was trimmed away")
    allow(Discourse).to receive(:warn_exception)
    stub_const(GitPatches::GitProgram, :SECONDS, 0) { expect(found).to be_empty }
    expect(Discourse).to have_received(:warn_exception).with(
      an_instance_of(GitPatches::GitProgram::Failed),
      message: "Failed to read the email of post #{post.id} as a patch",
    )
  end

  it "saves the patch of a post that has none because Git didn't work, and of no other" do
    posts = %w[git charset].map { |problem| [problem, old_post("Trimmed, or not: #{problem}")] }
    posts.each do |problem, post|
      post.custom_fields[GitPatches::SavedPatch::FIELD] = { "problem" => problem }
      post.save_custom_fields
    end
    save_all
    expect(posts.map { |_problem, post| patch_in(post) }).to eq([sent, nil])
    expect(diffs(posts.first.last)).to eq([sent.shown_diff])
  end

  it "passes over a patch that Discourse may have converted before it kept the email" do
    raw = FixtureEmail.raw(:single)
    [
      %W[iso-8859-1 caf\xE9],
      %W[KOI8-R \xC3\xC1\xCA],
      %W[UTF-8 caf\xE9],
      %w[UTF-8 café],
    ].each do |charset, word|
      type = "\nContent-Type: text/plain; charset=#{charset}\n\n"
      sent = raw.sub("\n\n") { type }.b.sub("warmer") { word.b }
      old_post("Trimmed away", raw_email: Email::Receiver.new(sent).raw_email)
    end
    expect(found).to be_empty
  end

  it "credits the account that sent a patch as its author" do
    user = Fabricate(:user, email: "ada@example.com")
    post = old_post("Something that was trimmed away", user: user)
    other = old_post("Something else that was trimmed")
    save_all
    ids = [post, other].map { |p| Post.find(p.id).custom_fields["git_patch"]["author_id"] }
    expect(ids).to eq([user.id, nil])
  end

  describe "the job that Discourse runs once after an upgrade" do
    it "saves the patches of posts with the diff in their text, and of no others" do
      posted = old_post("Greet by name\n\n#{diff_block}")
      changed = old_post("Greet by name\n\n#{diff_block.sub("Hello", "Goodbye")}")
      trimmed = old_post("Something that was trimmed away")
      Jobs::GitPatchesSavePostedDiffs.new.execute_onceoff({})

      expect(patch_in(posted)).to eq(sent)
      expect(posted.reload.raw).to eq("Greet by name")
      expect([patch_in(changed), patch_in(trimmed)]).to eq([nil, nil])
    end

    it "leaves a post as it is when Discourse may have converted its email" do
      diff =
        GitPatches::CodeBlock.new(FixtureEmail.patch(:sent_utf8).shown_diff, language: "diff").to_s
      raw = "Add a menu\n\n#{diff}".chomp
      post = old_post(raw, raw_email: FixtureEmail.raw(:sent_utf8))
      Jobs::GitPatchesSavePostedDiffs.new.execute_onceoff({})
      expect([post.reload.raw, patch_in(post)]).to eq([raw, nil])
      expect(post.custom_fields).not_to have_key(GitPatches::SavedPatch::FIELD)
    end

    it "waits for the plugin to be on, and then runs once" do
      raw = "Greet by name\n\n#{diff_block}".chomp
      post = old_post(raw)
      job = Jobs::GitPatchesSavePostedDiffs.new
      SiteSetting.git_patches_enabled = false
      job.execute({})
      expect([post.reload.raw, patch_in(post)]).to eq([raw, nil])
      expect(OnceoffLog.where(job_name: "GitPatchesSavePostedDiffs")).to be_empty

      SiteSetting.git_patches_enabled = true
      job.execute({})
      expect(post.reload.raw).to eq("Greet by name")
      expect(diffs(post)).to eq([sent.shown_diff])
      later = old_post(raw)
      job.execute({})
      expect(patch_in(later)).to be_nil
    end
  end

  describe "the task" do
    # A new application, as in the rake command, which loads each plugin's lib/tasks as it is
    # told to by the plugin loader and again as a Rails engine, once for each application.
    around do |example|
      original = Rake.application
      directory = Dir.pwd
      Rake::TaskManager.record_task_metadata = true
      Rake.application = Rake::Application.new
      Rake.application.options.rakelib = original.options.rakelib.dup
      Rake.application.load_rakefile
      example.run
    ensure
      Dir.chdir(directory)
      Rake.application = original
    end

    def run = capture_stdout { Rake::Task["git_patches:save"].tap(&:reenable).invoke }

    it "says what it does in Rake's list of tasks" do
      expect(Rake::Task["git_patches:save"].comment).to include("SAVE=1")
    end

    it "is in no folder that Rails would load tasks from as well" do
      expect(GitPatches::Engine.paths["lib/tasks"].expanded).to eq([])
    end

    it "has its body once, so that a run prints each post once" do
      post = old_post("Something that was trimmed away")
      expect(Rake::Task["git_patches:save"].actions.size).to eq(1)
      expect(run.scan(post.full_url).size).to eq(1)
    end

    it "lists the posts, says what it would publish, and saves nothing" do
      post = old_post("Something that was trimmed away")
      expect(run).to include(post.full_url, "Greet by name", "email address", "SAVE=1")
      expect(patch_in(post)).to be_nil
    end

    %w[0 1].each do |save|
      it "lists the posts that it leaves as they are, and why, with SAVE=#{save}" do
        left = old_post("Trimmed, of an email", raw_email: FixtureEmail.raw(:sent_utf8))
        unsafe = FixtureEmail.raw(:single).sub("A greeting", "A\e greeting")
        other = old_post("Trimmed, of another", raw_email: unsafe)
        reply = old_post("Trimmed, of a reply", raw_email: FixtureEmail.raw(:reply))
        saved = old_post("Something that was trimmed away")
        ENV["SAVE"] = save
        lines = run.lines.map(&:chomp)
        expect(lines).to include(
          "#{left.full_url} is left as it is, because of its email: #{I18n.t("git_patches.problems.converted")}",
          "#{other.full_url} is left as it is, because of its email: #{I18n.t("git_patches.problems.characters")}",
          "Posts left as they are: 2",
        )
        expect(lines.grep(/#{reply.full_url}\b/)).to be_empty
        expect([left, other].map { |post| patch_in(post) }).to eq([nil, nil])
        expect([left, other].map { |post| post.reload.raw }).to all(start_with("Trimmed, of an"))
        expect(patch_in(saved).present?).to be(save == "1")
      ensure
        ENV.delete("SAVE")
      end
    end

    it "lists a post whose patch is too large to keep, and saves nothing of it" do
      post = old_post("Something that was trimmed away")
      stub_const(GitPatches::SavedPatch, :LIMIT, 1) do
        expect(run).to include(
          "#{post.full_url} is left as it is, because of its email: it is larger than 10 MB",
        )
      end
    end

    it "stops while the plugin is off, which would leave what it saves unseen" do
      post = old_post("Something that was trimmed away")
      SiteSetting.git_patches_enabled = false
      ENV["SAVE"] = "1"
      said = capture_stderr { expect { run }.to raise_error(SystemExit) }
      expect(said).to include("git_patches_enabled")
      expect(patch_in(post)).to be_nil
    ensure
      ENV.delete("SAVE")
    end

    it "saves the patches with SAVE=1" do
      post = old_post("Something that was trimmed away")
      ENV["SAVE"] = "1"
      expect(run).to include("Patches saved: 1")
      expect(patch_in(post)).to eq(sent)
    ensure
      ENV.delete("SAVE")
    end
  end
end
