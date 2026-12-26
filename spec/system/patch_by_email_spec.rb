# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "../lib/fixture_email"

# A patch from the email that arrives to the commit in a reader's clone, with
# what people do in between, in a browser.
RSpec.describe "A patch sent by email" do
  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end
  fab!(:admin)

  let(:composer) { PageObjects::Components::Composer.new }

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
  end

  # As Discourse's mail receiver hands an email to the forum.
  def arrive(raw)
    uri = URI("#{Capybara.current_session.server.base_url}/admin/email/handle_mail.json")
    request = Net::HTTP::Post.new(uri)
    request["Api-Key"] = Fabricate(:api_key).key
    request["Api-Username"] = admin.username
    request.set_form_data("email_encoded" => [raw].pack("m0"))
    Net::HTTP.start(uri.host, uri.port) { |http| http.request(request) }
    Post.where(via_email: true).last
  end

  def git(dir, *args)
    _out, error, status = Open3.capture3(environment, "git", "-C", dir, *args)
    raise error unless status.success?
  end

  def environment
    {
      "GIT_CONFIG_GLOBAL" => File::NULL,
      "GIT_CONFIG_NOSYSTEM" => "1",
      "GIT_AUTHOR_NAME" => "Cy Reviewer",
      "GIT_AUTHOR_EMAIL" => "cy@example.com",
      "GIT_COMMITTER_NAME" => "Cy Reviewer",
      "GIT_COMMITTER_EMAIL" => "cy@example.com",
    }
  end

  # What a reader's clone has after they paste the command from the page.
  def commit_after(command)
    Dir.mktmpdir do |dir|
      git(dir, "init", "-q")
      File.write(File.join(dir, "greeting.rb"), "def greeting\n  \"Hello\"\nend\n")
      git(dir, "add", "-A")
      git(dir, "commit", "-q", "-m", "Start")
      output, status =
        Open3.capture2e(environment, "bash", "-o", "pipefail", "-c", command, chdir: dir)
      raise output unless status.success?
      Open3.capture2(environment, "git", "-C", dir, "log", "-1", "--format=%an <%ae>%n%B").first
    end
  end

  it "shows its diff, and makes its commit of the command that the page shows" do
    post = arrive(FixtureEmail.raw(:single))
    visit post.url

    expect(page).to have_css("pre code.lang-diff", text: "Hello, \#{name}")
    expect(page).to have_css(".cooked p", text: "Author: Ada Example")
    command = find("p.git-patches-apply code").text
    expect(command).to match(%r{\Acurl -fsSL http://\S+/git-patches/#{post.id}\.patch \| git am\z})

    local = command.sub(Discourse.base_url) { Capybara.current_session.server.base_url }
    expect(commit_after(local)).to start_with("Ada Example <ada@example.com>\nGreet by name\n")
  end

  it "isn't in the box that someone edits its post in" do
    post = arrive(FixtureEmail.raw(:single))
    sign_in(admin)
    visit post.url
    if page.has_css?(".show-more-actions")
      find(".topic-post .post-controls .show-more-actions").click
    end
    find(".topic-post .post-controls .edit").click

    expect(composer).to be_opened
    expect(composer.composer_input.value).to include("Greet by name")
    expect(composer.composer_input.value).not_to include("diff --git")

    composer.fill_content("Something else that an admin wrote here")
    composer.submit
    expect(page).to have_css(".cooked", text: "Something else that an admin wrote here")
    expect(page).to have_css("pre code.lang-diff", text: "diff --git")
  end

  it "goes away when an admin turns the plugin off, and comes back" do
    post = arrive(FixtureEmail.raw(:single))
    SiteSetting.git_patches_enabled = false
    visit post.url
    expect(page).to have_css(".cooked", text: "Greet by name")
    expect(page).to have_no_css("code.lang-diff")

    SiteSetting.git_patches_enabled = true
    visit post.url
    expect(page).to have_css("code.lang-diff", text: "diff --git")
  end

  it "shows a notice, and no part of a diff that is too long" do
    long = "#{"+#{"a" * 79}\n" * 2_000}-- \n"
    post = arrive(FixtureEmail.raw(:single).sub("-- \n") { long })
    visit post.url
    expect(page).to have_css(".cooked", text: "This diff is too long to show here.")
    expect(page).to have_css("code.lang-plaintext", text: "greeting.rb | 4 ++--")
    expect(page).to have_link("Patch file")
    expect(page).to have_no_css("code.lang-diff")
  end

  it "fits a phone's screen", mobile: true do
    post = arrive(FixtureEmail.raw(:sent_long_line))
    visit post.url
    expect(page).to have_css("code.lang-diff")
    wider = "document.documentElement.scrollWidth > document.documentElement.clientWidth"
    expect(page.evaluate_script(wider)).to be(false)
  end
end
