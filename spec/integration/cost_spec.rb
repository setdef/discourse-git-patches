# frozen_string_literal: true

require_relative "../lib/fixture_email"
require_relative "../lib/processor_time"

# The budgets have room for a machine ten times as slow, and are far from what a patch
# would cost if its cost grew with its square.
RSpec.describe "What a patch costs a forum" do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
  end

  let(:number) { (1..).each }

  # Emails that Discourse hasn't had.
  def emails(lines, count:)
    added = "+#{"a" * 98}\n" * lines
    raw = FixtureEmail.raw(:single).sub(/^-- $/) { "#{added}-- " }
    Array.new(count) do
      raw
        .sub(/^Message-ID:.*$/i) { "Message-ID: <#{number.next}@example.com>" }
        .sub("by name") { "person #{number.next}" }
    end
  end

  def seconds_to_take(emails, plugin:)
    SiteSetting.git_patches_enabled = plugin
    ProcessorTime.of { emails.each { |raw| FixtureEmail.receiver(raw).process! } } / emails.size
  end

  it "is less than a second more for an ordinary patch than without the plugin" do
    [true, false].each { |plugin| seconds_to_take(emails(1, count: 2), plugin: plugin) }
    with = seconds_to_take(emails(20, count: 5), plugin: true)
    without = seconds_to_take(emails(20, count: 5), plugin: false)
    expect(with - without).to be < 1
  end

  it "is less than 15 seconds for a patch of 9 MB" do
    expect(seconds_to_take(emails(90_000, count: 1), plugin: true)).to be < 15
  end
end
