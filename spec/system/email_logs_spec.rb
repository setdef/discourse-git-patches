# frozen_string_literal: true

require_relative "../lib/fixture_email"

# What a forum's staff see of the patches that Discourse's limits hold back.
RSpec.describe "The email logs of a forum that takes patches" do
  fab!(:category) { Fabricate(:category, email_in: "patches@example.com") }
  fab!(:admin)
  fab!(:ada) do
    Fabricate(:user, email: "ada@example.com", trust_level: 2, refresh_auto_groups: true)
  end

  let(:posted) { "[PATCH 1/2] Greet by name" }
  let(:held_back) { "[PATCH 2/2] Greet by name" }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    sign_in(admin)
  end

  # Discourse has its limits in the block alone, since they are on its pages too.
  def with_limits
    RateLimiter.enable
    yield
  ensure
    RateLimiter.disable
  end

  def send_series
    [posted, held_back].each
      .with_index(1) do |title, number|
        raw = FixtureEmail.raw(:single).sub("[PATCH] Greet by name") { title }
        raw = raw.sub("warmer") { "warmer #{number}" }
        raw = raw.sub("To:") { "Message-ID: <#{number}@example.com>\nTo:" }
        with_limits { Email::Processor.process!(raw.b, source: :pop3_poll) }
      end
  end

  def row(tab, title)
    visit "/admin/email-logs/#{tab}"
    find("tr[data-test-email-log-row-id]", text: title)
  end

  it "have a patch that waits on the Received tab alone, with no link to a post" do
    send_series
    expect(row("received", posted)).to have_link(posted)
    expect(row("received", held_back)).to have_no_link
    visit "/admin/email-logs/rejected"
    expect(page).to have_css(".email-list", text: I18n.t("admin_js.admin.email.logs.none"))
  end

  it "have a refused patch on the Rejected tab, with the email to its sender" do
    SiteSetting.max_topics_per_day = 1
    send_series
    RateLimiter.new(ada, "create_topic", 1, 15).clear!
    GitPatches::WaitingEmail.update_all(try_at: 1.minute.ago)
    with_limits { GitPatches::WaitingEmail.receive_due }
    row("rejected", held_back).click_link("RateLimiter::LimitExceeded")
    expect(page).to have_field(with: /maximum new topics allowed per day/)
  end
end
