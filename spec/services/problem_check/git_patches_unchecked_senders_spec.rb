# frozen_string_literal: true

RSpec.describe ProblemCheck::GitPatchesUncheckedSenders do
  subject(:check) { described_class.new }

  fab!(:category) { Fabricate(:category, email_in: "patches@example.com") }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
  end

  it "warns while Discourse checks no sender, with a link to the guide" do
    expect(check).to have_a_problem.with_message(
      I18n.t("dashboard.problem.git_patches_unchecked_senders"),
    )
    expect(I18n.t("dashboard.problem.git_patches_unchecked_senders")).to include(
      "docs/check-senders.md",
      "{{setting:email_in_authserv_id}}",
    )
  end

  it "stops once the setting has a name" do
    SiteSetting.email_in_authserv_id = "mail.example.com"
    expect(check).to be_chill_about_it
  end

  it "is on the dashboard's list of checks" do
    expect(ProblemCheck.checks.to_a).to include(described_class)
  end

  it "doesn't run on a forum that takes no email, or with the plugin off" do
    expect(described_class).to be_enabled

    SiteSetting.email_in = false
    expect(described_class).not_to be_enabled

    SiteSetting.email_in = true
    SiteSetting.git_patches_enabled = false
    expect(described_class).not_to be_enabled

    SiteSetting.git_patches_enabled = true
    [nil, ""].each do |address|
      category.update_columns(email_in: address)
      expect(described_class).not_to be_enabled
    end
  end

  it "puts the warning on the dashboard until the setting has a name" do
    AdminNotice.problem.destroy_all
    check.run
    expect(AdminNotice.problem.map(&:identifier)).to include("git_patches_unchecked_senders")
    SiteSetting.email_in_authserv_id = "mail.example.com"
    check.run
    expect(AdminNotice.problem.map(&:identifier)).not_to include("git_patches_unchecked_senders")
  end
end
