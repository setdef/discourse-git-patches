# frozen_string_literal: true

require_relative "../lib/fixture_email"
require_relative "../support/email_jobs"

# Discourse refuses a post whose text is that of another by the same member in the last
# minutes. The text of a patch's post is its commit message.
RSpec.describe "A patch with the message of another" do
  include EmailJobs

  fab!(:admin)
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

  let(:first) { patch("[PATCH] Greet by name") }
  let(:second) { patch("[PATCH v2] Greet by name", greeting: "Hi") }
  let(:too_similar) { "Body is too similar to what you recently posted" }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    # Discourse's default. In its specs, Discourse has 0, and takes the same text again.
    SiteSetting.unique_posts_mins = 5
    Jobs.run_later!
    freeze_time Time.zone.now.beginning_of_minute
  end

  # An email of a patch that puts this greeting in a file, as Git sends it at this moment.
  def patch(subject, greeting: "Hello")
    FixtureEmail
      .raw(:single)
      .sub("[PATCH] Greet by name") { subject }
      .sub('+  "Hello') { "+  \"#{greeting}" }
      .sub(/^Date: .*/) { "Date: #{Time.zone.now.rfc2822}" }
      .sub("To:") { "Message-ID: <#{SecureRandom.hex}@example.com>\nTo:" }
  end

  def titles = Topic.where(category_id: category.id).order(:id).pluck(:title)

  def errors = IncomingEmail.errored.order(:id).pluck(:error)

  def answers = ActionMailer::Base.deliveries.map { |answer| answer.text_part.body.to_s }

  def expect_refused(raw)
    before = Post.count
    expect { poll(raw) }.to change { IncomingEmail.errored.count }.by(1)
    expect(IncomingEmail.errored.last.error).to eq("Email::Receiver::InvalidPost")
    expect(Post.count).to eq(before)
  end

  { "by direct delivery" => :deliver, "over POP3" => :poll }.each do |way, bring|
    describe "that comes #{way}" do
      it "is posted a minute after the other when its changes are others" do
        public_send(bring, first)
        work_for(1.minute)
        public_send(bring, second)
        work_off
        expect(titles).to eq(["[PATCH] Greet by name", "[PATCH v2] Greet by name"])
        expect(answers).to be_empty
      end

      it "is posted in its turn when it is of a series that is sent at once" do
        RateLimiter.enable
        subjects = (1..3).map { |number| "[PATCH #{number}/3] Fix a few typos" }
        subjects.each_with_index do |subject, index|
          public_send(bring, patch(subject, greeting: "Hello #{index}"))
        end
        work_for(14.seconds)
        expect(titles).to eq(subjects.first(1))
        work_for(16.seconds)
        expect(titles).to eq(subjects)
      end

      it "is refused when its changes are the same" do
        public_send(bring, first)
        work_for(4.minutes)
        public_send(bring, patch("[PATCH RESEND] Greet by name"))
        work_off
        expect(titles).to eq(["[PATCH] Greet by name"])
        expect(errors).to eq(["Email::Receiver::InvalidPost"])
        expect(answers.sole).to include(too_similar)
      end
    end
  end

  it "is refused when it is the first version again, after a second" do
    [first, second].each { |raw| poll(raw) }
    expect_refused(patch("[PATCH v3] Greet by name"))
  end

  it "is posted when another member sent the other, with the same changes" do
    Fabricate(:user, email: "cy@example.com", trust_level: 2, refresh_auto_groups: true)
    [first, patch("[PATCH RESEND] Greet by name").sub("ada@", "cy@")].each { |raw| poll(raw) }
    expect(Post.order(:id).map { |post| post.user.email }).to eq(%w[ada@example.com cy@example.com])
    expect(Post.pluck(:raw).uniq.size).to eq(1)
  end

  it "is posted, or refused, by its changes in a topic too" do
    SiteSetting.manual_polling_enabled = true
    SiteSetting.reply_by_email_address = "reply+%{reply_key}@example.com"
    SiteSetting.reply_by_email_enabled = true
    SiteSetting.find_related_post_with_key = false
    poll(first)
    answering = "In-Reply-To: <#{Post.last.incoming_email.message_id}>\nTo:"
    poll(second.sub("To:") { answering })
    expect(Post.last.topic.posts_count).to eq(2)
    expect_refused(patch("[PATCH v3] Greet by name", greeting: "Hi").sub("To:") { answering })
  end

  describe "when a moderator has just approved the other" do
    before do
      category.category_setting.update!(require_topic_approval: true)
      poll(first)
      ReviewableQueuedPost.pending.sole.perform(admin, :approve_post)
    end

    it "waits for a moderator too when its changes are others" do
      poll(second)
      expect(errors).to be_empty
      ReviewableQueuedPost.pending.sole.perform(admin, :approve_post)
      expect(titles).to eq(["[PATCH] Greet by name", "[PATCH v2] Greet by name"])
    end
  end

  it "is posted with the same changes when the other wasn't offered" do
    poll(first.sub("A greeting", "A \e greeting"))
    poll(patch("[PATCH RESEND] Greet by name").sub("A greeting", "A \uFFFD greeting"))
    problems = Post.order(:id).map { |post| GitPatches::SavedPatch.problem_of(post) }
    expect(problems).to eq(["characters", nil])
    expect(Post.pluck(:raw).uniq.size).to eq(1)
  end

  it "lets its sender change the title of the other" do
    [first, second].each { |raw| poll(raw) }
    topic = Topic.find_by(title: "[PATCH] Greet by name")
    change = { title: "[PATCH] Greet by name, please" }
    expect(PostRevisor.new(topic.first_post).revise!(ada, change)).to be(true)
  end

  describe "when it isn't a patch" do
    fab!(:cy) { Fabricate(:user, trust_level: 4, refresh_auto_groups: true) }

    def write(number)
      title = "A greeting for everyone, number #{number}"
      PostCreator.create!(cy, title: title, raw: "Hello to all #{number} of you who read this.")
    end

    # Yields three numbers. Discourse remembers some of what it asks for the first, and the
    # plugin looks for no patch at the last.
    def expect_no_more_queries
      _first, looking, not_looking =
        (1..3).map do |number|
          allow(GitPatches::SavedPatch).to receive(:contents_of) if number == 3
          track_sql_queries { yield number }.size
        end
      expect(looking).to eq(not_looking)
    end

    it "costs the database nothing more to post" do
      expect_no_more_queries { |number| write(number) }
    end

    {
      "edit" => ->(post) do
        PostRevisor.new(post).revise!(post.user, raw: "#{post.raw} And welcome.")
      end,
      "give another date" => ->(post) do
        TopicTimestampChanger.new(topic_id: post.topic_id, timestamp: 1.day.ago).change!
      end,
    }.each do |what, change|
      it "costs the database nothing more to #{what}" do
        posts = (1..3).to_h { |number| [number, Post.find(write(number).id)] }
        expect_no_more_queries { |number| change.call(posts[number]) }
      end
    end
  end
end
