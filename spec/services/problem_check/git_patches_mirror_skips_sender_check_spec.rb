# frozen_string_literal: true

RSpec.describe ProblemCheck::GitPatchesMirrorSkipsSenderCheck do
  subject(:check) { described_class.new }

  fab!(:category) { Fabricate(:category, email_in: "patches@example.com") }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    SiteSetting.email_in_authserv_id = "mail.example.com"
  end

  it "warns while a category that takes email is a mailing list mirror" do
    category.update!(mailinglist_mirror: true)
    expect(check).to have_a_problem.with_message(
      I18n.t("dashboard.problem.git_patches_mirror_skips_sender_check"),
    )
  end

  it "doesn't warn about a mirror that takes no email" do
    [nil, ""].each do |address|
      Fabricate(:category, mailinglist_mirror: true).update_columns(email_in: address)
      expect(check).to be_chill_about_it
    end
  end

  it "doesn't warn about a category that isn't a mirror" do
    expect(check).to be_chill_about_it
  end

  it "is on the dashboard's list of checks" do
    expect(ProblemCheck.checks.to_a).to include(described_class)
  end

  it "doesn't run where no sender is checked, or with the plugin off" do
    expect(described_class).to be_enabled

    SiteSetting.email_in_authserv_id = ""
    expect(described_class).not_to be_enabled

    SiteSetting.email_in_authserv_id = "mail.example.com"
    SiteSetting.git_patches_enabled = false
    expect(described_class).not_to be_enabled
  end
end
