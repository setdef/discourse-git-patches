# frozen_string_literal: true

require_relative "../lib/fixture_email"
require_relative "../lib/unlike_utf8"
require_relative "../support/email_jobs"

RSpec.describe GitPatches::WaitingEmail do
  include EmailJobs

  fab!(:category) { Fabricate(:category, email_in: "patches@example.com") }
  fab!(:ada) do
    Fabricate(
      :user,
      email: "ada@example.com",
      trust_level: 2,
      created_at: 1.year.ago,
      refresh_auto_groups: true,
    )
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    RateLimiter.enable
    Jobs.run_later!
    freeze_time Time.zone.now.beginning_of_minute
  end

  def title(number) = "[PATCH #{number}/30] Greet by name"

  # A patch of a series, with the headers that `git send-email --no-thread` gives it.
  # sent: how many seconds after the first patch it was sent.
  def patch(number, sent: number)
    FixtureEmail
      .raw(:single)
      .sub("[PATCH] Greet by name") { title(number) }
      .sub("warmer") { "warmer #{number}" }
      .sub(/^Date: .*/) { "Date: #{(Time.zone.now - 60 + sent).rfc2822}" }
      .sub("To:") { "Message-ID: <20261226120000.4242-#{number}-ada@example.com>\nTo:" }
  end

  # The same patch, as another mail server hands it on.
  def copy(number) = "Received: from relay.example.com\n#{patch(number)}"

  # An email like the patch, with no patch in it.
  def letter(number) = patch(number).sub(/^---\n.*/m, "").sub("[PATCH", "[LETTER")

  def posts = Post.where(via_email: true).order(:id)

  def titles = posts.map { |post| post.topic.title }

  def answers = ActionMailer::Base.deliveries

  def refused = IncomingEmail.errored.order(:id).pluck(:subject)

  def waiting
    IncomingEmail.where(id: described_class.select(:incoming_email_id)).order(:id).pluck(:subject)
  end

  # Has two patches arrive, of which the second waits.
  def make_one_wait
    [1, 2].each { |number| poll(patch(number)) }
    expect(titles).to eq([title(1)])
    expect(waiting).to eq([title(2)])
  end

  def expect_one_post_each
    work_for(1.hour)
    expect(titles).to eq([title(1), title(2)])
    expect(described_class.count).to eq(0)
  end

  def forget_forum
    posts.each(&:destroy!)
    Topic.where(category_id: category.id).destroy_all
    IncomingEmail.destroy_all
    %w[create_topic create_post topics-per-day].each do |type|
      RateLimiter.new(ada, type, 1, 1).clear!
    end
    forget_jobs
  end

  { "by direct delivery" => :deliver, "over POP3" => :poll }.each do |way, bring|
    describe "of a series that a member sends at once, #{way}" do
      it "becomes a post as soon as Discourse's limit on the time between topics is over" do
        (1..3).each { |number| public_send(bring, patch(number)) }
        work_for(14.seconds)
        expect(titles).to eq([title(1)])
        expect(waiting).to eq([title(2), title(3)])
        work_for(1.second)
        expect(titles).to eq([title(1), title(2)])
        work_for(15.seconds)
        expect(titles).to eq([title(1), title(2), title(3)])
        expect(described_class.count).to eq(0)
        expect(answers).to be_empty
      end

      it "becomes a post when only the job of each minute runs" do
        (1..3).each { |number| public_send(bring, patch(number)) }
        work_each_minute_for(2.minutes)
        expect(titles).to eq([title(1), title(2), title(3)])
      end

      it "is refused, with one answer, when the member is over the limit of a day" do
        # Each patch takes time to receive, and CI gives an example only so much.
        SiteSetting.max_topics_per_day = 2
        (1..5).each { |number| public_send(bring, patch(number)) }
        work_for(10.minutes)
        expect(titles).to eq((1..2).map { |number| title(number) })
        expect(refused).to eq((3..5).map { |number| title(number) })
        expect(described_class.count).to eq(0)
        expect(answers.size).to eq(1)
      end

      it "has the post and the patch file of one that didn't wait" do
        raws = [patch(2), *UnlikeUTF8.emails.values.first(2)]
        unlimited = raws.map { |raw| without_limits { public_send(bring, raw) } }
        waited =
          raws.map do |raw|
            [patch(1), raw].each { |email| public_send(bring, email) }
            work_off
            expect(waiting.size).to eq(1)
            work_for(15.seconds)
            last_post
          end
        expect(waited).to eq(unlimited)
      end
    end
  end

  # What the email has as a post when Discourse has no limits.
  def without_limits
    RateLimiter.disable
    yield
    work_off
    last_post
  ensure
    RateLimiter.enable
  end

  # What the last post has. The forum then forgets it, and all that led to it.
  def last_post
    post = posts.last
    kept = {
      **post.slice(:raw, :created_at, :user_id, :raw_email).symbolize_keys,
      title: post.topic.title,
      cooked: post.cooked.gsub("/#{post.id}.patch", ""),
      file: GitPatches::PatchFile.new(GitPatches::SavedPatch.of(post)).to_s,
    }
    forget_forum
    kept
  end

  describe "in its turn" do
    it "comes in the order in which the member sent them, whatever order they arrive in" do
      [1, 4, 2, 3].each { |number| poll(patch(number)) }
      work_for(1.minute)
      expect(titles).to eq((1..4).map { |number| title(number) })
    end

    it "comes in the order in which they arrive when they were sent in one second" do
      [1, 3, 2].each { |number| poll(patch(number, sent: 1)) }
      work_for(1.minute)
      expect(titles).to eq([title(1), title(3), title(2)])
    end

    it "comes for one that Discourse was given with no word of the way it came" do
      (1..2).each { |number| Email::Processor.process!(patch(number)) }
      expect_one_post_each
    end

    [15.seconds, 40.seconds].each do |time|
      it "comes before one that arrives #{time.inspect} later, when the limit is over" do
        (1..3).each { |number| poll(patch(number)) }
        freeze_time time.from_now
        poll(patch(4))
        expect(titles).to eq([title(1)])
        work_for(1.minute)
        expect(titles).to eq((1..4).map { |number| title(number) })
      end
    end

    it "is at once for a patch whose series lacks the ones before it" do
      poll(patch(2))
      expect(titles).to eq([title(2)])
      poll(patch(1))
      work_for(15.seconds)
      expect(titles).to eq([title(2), title(1)])
    end

    it "is at once for the patch of another member" do
      Fabricate(:user, email: "cy@example.com", trust_level: 2, refresh_auto_groups: true)
      make_one_wait
      work_for(10.seconds)
      (3..4).each { |number| poll(patch(number).gsub("ada@", "cy@")) }
      expect(titles).to eq([title(1), title(3)])
      work_for(5.seconds)
      expect(titles).to eq([title(1), title(3), title(2)])
      work_for(10.seconds)
      expect(titles).to eq([title(1), title(3), title(2), title(4)])
    end

    it "is read once each time that a limit is over, however many wait" do
      (1..9).each { |number| poll(patch(number)) }
      allow(GitPatches::MailReader).to receive(:read).and_call_original
      work_for(14.seconds)
      expect(GitPatches::MailReader).not_to have_received(:read)
      work_for(1.second)
      expect(GitPatches::MailReader).to have_received(:read).twice
    end
  end

  describe "for longer than most" do
    it "becomes a post, or is refused, within an hour" do
      SiteSetting.rate_limit_create_topic = 15.minutes.to_i
      (1..6).each { |number| poll(patch(number)) }
      work_for(50.minutes)
      expect(titles).to eq((1..4).map { |number| title(number) })
      expect(refused).to eq([title(5), title(6)])
      expect(described_class.count).to eq(0)
      expect(answers.first.text_part.body.to_s).to include("Please wait 15 minutes")
    end

    it "is a post when a limit is over just in time, and not a second later" do
      SiteSetting.rate_limit_create_topic = 50.minutes.to_i
      make_one_wait
      expect_one_post_each
      forget_forum
      SiteSetting.rate_limit_create_topic = 50.minutes.to_i + 1
      [1, 2].each { |number| poll(patch(number)) }
      expect(refused).to eq([title(2)])
    end

    it "is refused at once when no wait would help" do
      SiteSetting.max_topics_per_day = 0
      poll(patch(1))
      expect(refused).to eq([title(1)])
    end

    it "becomes a post, or is refused, when the forum was down for longer than that" do
      (1..4).each { |number| poll(patch(number)) }
      forget_jobs
      freeze_time 51.minutes.from_now
      work_each_minute_for(1.minute)
      expect(titles).to eq([title(1), title(2)])
      expect(refused).to eq([title(3), title(4)])
      expect(described_class.count).to eq(0)
    end

    it "has its last try in time when the limit is over later for the others" do
      SiteSetting.rate_limit_create_topic = 40.minutes.to_i
      make_one_wait
      work_for(30.minutes)
      poll(patch(3, sent: -30.minutes))
      RateLimiter.new(ada, "create_topic", 1, 40.minutes).tap(&:clear!).performed!
      work_for(19.minutes)
      expect(waiting).to contain_exactly(title(2), title(3))
      work_each_minute_for(1.minute)
      expect(refused).to eq([title(2)])
      expect(waiting).to eq([title(3)])
    end
  end

  describe "and is refused" do
    before { SiteSetting.max_topics_per_day = 1 }

    it "has an answer that says why, and to look for the others" do
      SiteSetting.title = "Greeter"
      make_one_wait
      work_for(15.seconds)
      answer = answers.first
      expect(answer.to).to eq(["ada@example.com"])
      expect(answer.subject).to eq("[Greeter] Email issue -- Too Many Topics")
      expect(answer.text_part.body.to_s).to eq(<<~TEXT)
        We're sorry, but the forum didn't post your patch titled [PATCH 2/30] Greet by name.

        You’ve reached the maximum new topics allowed per day. You can create more new topics in 23 hours.

        The forum sends an email like this once a day, so other patches of yours may have been refused too. Look for them at #{Discourse.base_url}. When the limit is over, send again those that aren't there.
      TEXT
      expect(EmailLog.last.email_type).to eq("git_patches_limit_reached")
    end

    it "has an answer once a day, also after Discourse answered another email" do
      poll(patch(1))
      work_for(1.minute)
      poll(patch(1).sub("-1-ada", "-9-ada"))
      expect(answers.size).to eq(1)
      [2, 3].each { |number| poll(patch(number)) }
      work_off
      expect(answers.size).to eq(2)
      freeze_time Time.zone.now.tomorrow.beginning_of_day
      RateLimiter.new(ada, "topics-per-day", 1, 1.day).tap(&:clear!).performed!
      poll(patch(4))
      work_off
      expect(answers.last.text_part.body.to_s).to include(title(4))
      expect(answers.size).to eq(3)
    end

    it "has an answer when another member had one that day" do
      Fabricate(:user, email: "cy@example.com", trust_level: 2, refresh_auto_groups: true)
      [patch(1), patch(2), patch(3).gsub("ada@", "cy@"), patch(4).gsub("ada@", "cy@")].each do |raw|
        poll(raw)
      end
      work_for(15.seconds)
      expect(answers.map(&:to)).to contain_exactly(["ada@example.com"], ["cy@example.com"])
    end

    it "has one answer when several are refused at once, before that is sent" do
      poll(patch(1))
      freeze_time 1.minute.from_now
      (2..4).each { |number| poll(patch(number)) }
      expect(Jobs::GitPatchesAnswer.jobs.size).to eq(1)
      work_off
      expect(answers.first.text_part.body.to_s).to include(title(2))
      expect(refused).to eq((2..4).map { |number| title(number) })
    end

    it "keeps back no other patch while the mail server fails, and is answered after" do
      poll(patch(1))
      freeze_time 1.minute.from_now
      poll(patch(2))
      allow(Email::Sender).to receive(:new).and_raise(Errno::ECONNREFUSED)
      answer = Jobs::GitPatchesAnswer.jobs.first["args"].first
      allow(Discourse).to receive(:handle_job_exception)
      expect { Jobs::GitPatchesAnswer.new.perform(answer) }.to raise_error(StandardError)
      SiteSetting.max_topics_per_day = 5
      poll(patch(3))
      expect(titles).to eq([title(1), title(3)])
      expect(described_class.count).to eq(0)
      allow(Email::Sender).to receive(:new).and_call_original
      work_off
      expect(answers.size).to eq(1)
    end

    it "is among the refused emails for the staff, with the answer, and wasn't before" do
      make_one_wait
      record = -> { IncomingEmail.find_by(subject: title(2)) }
      expect(record.call).to have_attributes(error: nil, post_id: nil, rejection_message: nil)
      work_for(15.seconds)
      expect(record.call.error).to eq("RateLimiter::LimitExceeded")
      expect(record.call.rejection_message).to eq(answers.first.text_part.body.to_s)
    end

    it "has Discourse's answer when it breaks another rule meanwhile" do
      make_one_wait
      ada.update!(silenced_till: 1.year.from_now)
      work_for(15.seconds)
      expect(IncomingEmail.errored.pluck(:error)).to eq(["Email::Receiver::SilencedUserError"])
      expect(answers.map(&:subject)).to eq(["[Discourse] Email issue -- Silenced User"])
      expect(described_class.count).to eq(0)
    end
  end

  describe "and comes more than once" do
    it "is one post when a mail server delivers it again" do
      make_one_wait
      [patch(2), copy(2)].each { |raw| poll(raw) }
      expect(described_class.count).to eq(1)
      expect_one_post_each
      [patch(2), copy(2)].each { |raw| poll(raw) }
      expect_one_post_each
    end

    # Discourse has no record of an email for a moment as it is received again.
    it "is one post when a copy comes in that moment" do
      make_one_wait
      copies = [copy(2)]
      allow(SiteSetting).to receive(:ignore_by_title).and_wrap_original do |original|
        expect(IncomingEmail.where(subject: title(2))).to be_empty if copies.any?
        copies.shift.try { |raw| poll(raw) }
        original.call
      end
      work_for(15.seconds)
      expect(copies).to be_empty
      work_each_minute_for(1.minute)
      expect_one_post_each
    end

    it "is one post when Discourse tries again by itself" do
      [1, 2].each { |number| deliver(patch(number)) }
      work_off
      [10.seconds, 1.minute].each do |time|
        deliver(patch(2))
        work_for(time)
      end
      expect_one_post_each
    end

    it "is one post when Discourse forgets its first try, and tries again by itself" do
      [1, 2].each { |number| deliver(patch(number)) }
      work_off
      IncomingEmail.where(post_id: nil).delete_all
      deliver(patch(2))
      expect_one_post_each
    end

    it "is one post when two jobs receive it at once" do
      make_one_wait
      freeze_time 15.seconds.from_now
      other = nil
      allow(ScreenedEmail).to receive(:should_block?).and_wrap_original do |original, address|
        other ||= Thread.new { receive_waiting }.tap { |thread| thread.join(0.5) }
        original.call(address)
      end
      receive_waiting
      other.join
      expect_one_post_each
    end
  end

  describe "when the forum stops while it is received" do
    before do
      make_one_wait
      freeze_time 15.seconds.from_now
    end

    # A job that is running has an Interrupt when Sidekiq stops.
    def stop_at(object, method)
      allow(object).to receive(method).and_raise(Interrupt)
      expect { described_class.receive_due }.to raise_error(Interrupt)
      allow(object).to receive(method).and_call_original
    end

    # Stops the forum once the database has run a statement that starts so.
    def stop_after(statement, &block)
      stop = ->(*, payload) { raise Interrupt if payload[:sql].start_with?(statement) }
      expect do
        ActiveSupport::Notifications.subscribed(stop, "sql.active_record", &block)
      end.to raise_error(Interrupt)
    end

    [
      'UPDATE "git_patches_waiting_emails"',
      'DELETE FROM "incoming_emails"',
      'INSERT INTO "incoming_emails"',
    ].each do |statement|
      it "becomes a post when it stops after #{statement}" do
        stop_after(statement) { described_class.receive_due }
        work_each_minute_for(1.minute)
        expect_one_post_each
      end
    end

    it "becomes a post when Discourse had no record of it yet" do
      stop_at(User, :find_by_email)
      expect(IncomingEmail.count).to eq(1)
      work_each_minute_for(1.minute)
      expect_one_post_each
    end

    it "becomes a post when it had none yet" do
      stop_at(PostCreator, :new)
      expect(IncomingEmail.count).to eq(2)
      work_each_minute_for(1.minute)
      expect_one_post_each
    end

    it "is one post when it had one" do
      stop_at(PostJobsEnqueuer, :new)
      expect(titles.size).to eq(2)
      work_each_minute_for(1.minute)
      expect_one_post_each
    end

    it "is one post when its member has deleted it since" do
      stop_at(PostJobsEnqueuer, :new)
      PostDestroyer.new(Discourse.system_user, posts.last).destroy
      work_each_minute_for(1.minute)
      expect(Post.with_deleted.where(via_email: true).count).to eq(2)
    end

    it "is one post to review when it had that" do
      category.category_setting.update!(require_topic_approval: true)
      stop_at(ReviewableScore, :types)
      work_each_minute_for(1.minute)
      expect(ReviewableQueuedPost.pending.count).to eq(1)
      expect(titles).to eq([title(1)])
      expect(described_class.count).to eq(0)
    end

    it "becomes a post when a post of the same member was made meanwhile" do
      stop_at(PostCreator, :new)
      Fabricate(:post, user: ada, raw_email: patch(9), via_email: false)
      Fabricate(:reviewable_queued_post, target_created_by: ada)
      work_each_minute_for(1.minute)
      expect_one_post_each
    end
  end

  describe "while the plugin is turned off" do
    before { make_one_wait }

    it "becomes a post, trimmed as Discourse trims any email" do
      SiteSetting.git_patches_enabled = false
      expect_one_post_each
      expect(posts.last.raw).to include("warmer 2")
      expect(posts.last.raw).not_to include("diff --git")
      expect(posts.last.custom_fields).not_to include(GitPatches::SavedPatch::FIELD)
    end

    it "is refused with an answer over the limit of a day" do
      SiteSetting.max_topics_per_day = 1
      SiteSetting.git_patches_enabled = false
      work_for(1.minute)
      expect(refused).to eq([title(2)])
      expect(answers.size).to eq(1)
    end

    it "is gone when an admin anonymizes its sender's account" do
      SiteSetting.git_patches_enabled = false
      Jobs.run_immediately!
      UserAnonymizer.make_anonymous(ada)
      expect(described_class.count).to eq(0)
    end

    it "is gone when an admin deletes its sender's account" do
      SiteSetting.git_patches_enabled = false
      UserDestroyer.new(Discourse.system_user).destroy(ada, delete_posts: true)
      expect(described_class.count).to eq(0)
    end
  end

  it "stays when an admin anonymizes or deletes another account" do
    make_one_wait
    others = Fabricate.times(2, :user)
    Jobs.with_immediate_jobs { UserAnonymizer.make_anonymous(others.first) }
    UserDestroyer.new(Discourse.system_user).destroy(others.last)
    expect_one_post_each
  end

  describe "of another kind" do
    # What becomes of emails that come at once, by both ways, and then what the forum has.
    def outcome_of(raws)
      raws.each { |raw| deliver(raw) }
      work_for(1.hour)
      errors =
        raws.map do |raw|
          poll(raw.gsub("20261226120000", "20261226130000").sub("Greet", "Greet again"))
          nil
        rescue RateLimiter::LimitExceeded => e
          e.class
        end
      records = IncomingEmail.order(:id).pluck(:subject, :error)
      [errors, records, titles, answers.size, described_class.count].tap { forget_forum }
    end

    def on_and_off(raws)
      [true, false].map do |on|
        SiteSetting.git_patches_enabled = on
        outcome_of(raws)
      end
    end

    it "gets what it gets without the plugin, when it has no patch" do
      cover = letter(1).sub("[LETTER 1/30]", "[PATCH 0/30]").sub("4242-1-", "4242-0-")
      on, off = on_and_off([cover, letter(1), letter(2)])
      expect(on).to eq(off)
      expect(on.first).to eq([nil, *[RateLimiter::LimitExceeded] * 2])
      expect(on.last(2)).to eq([0, 0])
    end

    it "gets what it gets without the plugin, when it has a patch while the plugin is off" do
      SiteSetting.git_patches_enabled = false
      errors, _records, posted, *rest = outcome_of([patch(1), patch(2)])
      expect(errors).to eq([nil, RateLimiter::LimitExceeded])
      expect(posted.size).to eq(2)
      expect(rest).to eq([0, 0])
    end

    it "doesn't wait behind patches, and isn't kept" do
      make_one_wait
      freeze_time 15.seconds.from_now
      poll(letter(3))
      expect(titles).to eq([title(1), "[LETTER 3/30] Greet by name"])
    end
  end

  it "is received by a job that Discourse runs each minute" do
    job = Jobs::GitPatchesReceiveWaiting
    expect(MiniScheduler::Manager.discover_schedules).to include(job)
    expect(job.every).to eq(1.minute)
  end

  it "isn't looked for when a post isn't made of a patch" do
    author = Fabricate(:user, trust_level: 4, refresh_auto_groups: true)
    text = { title: "A greeting for everyone", raw: "Hello to everyone who reads this." }
    queries =
      track_sql_queries do
        PostCreator.create!(author, text)
        poll(letter(1))
      end
    expect(titles.size).to eq(1)
    expect(queries.grep(/git_patches_waiting/)).to be_empty
  end

  it "keeps no other from its turn when Discourse fails on it" do
    allow(Discourse).to receive(:warn_exception)
    Fabricate(:user, email: "cy@example.com", trust_level: 2, refresh_auto_groups: true)
    make_one_wait
    (3..4).each { |number| poll(patch(number).gsub("ada@", "cy@")) }
    freeze_time 15.seconds.from_now
    allow(Email::Processor).to receive(:process!).and_wrap_original do |original, raw, **options|
      raise "broken" if raw.include?(title(2))
      original.call(raw, **options)
    end
    described_class.receive_due
    expect(titles).to eq([title(1), title(3), title(4)])
    expect(waiting).to eq([title(2)])
    expect(Discourse).to have_received(:warn_exception).once.with(
      an_instance_of(RuntimeError),
      message: "Failed to post a patch that waited",
    )
  end
end
