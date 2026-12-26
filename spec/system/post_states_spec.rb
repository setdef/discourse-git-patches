# frozen_string_literal: true

require "cgi"
require_relative "../lib/fixture_email"

# Keeps a picture of a patch's post in each of its states in tmp/screenshots, and a page of
# all of them, index.html, to look at.
RSpec.describe "The post of a patch" do
  folder = File.expand_path("../../tmp/screenshots", __dir__)
  pictures = {}

  fab!(:category) do
    Fabricate(:category, email_in: "patches@example.com", email_in_allow_strangers: true)
  end
  fab!(:admin)

  before do
    enable_current_plugin
    SiteSetting.email_in = true
    Jobs.run_immediately!
  end

  def arrive(raw) = FixtureEmail.receiver(raw).process!

  def single = FixtureEmail.raw(:single)

  # Puts a picture on the page, with what it is of.
  keep =
    lambda do |file, what|
      pictures[file] = what
      rows =
        pictures.map { |name, text| "<h2>#{CGI.escapeHTML(text)}</h2>\n<img src=\"#{name}\">\n" }
      head = "<!doctype html>\n<meta charset=\"utf-8\">\n<title>The post of a patch</title>\n"
      style = "<style>img { border: 1px solid; max-width: 100% }</style>\n"
      File.write(File.join(folder, "index.html"), head + style + rows.join)
    end

  # Keeps a picture of the post that the block returns, once its page has the text.
  define_singleton_method(:picture) do |what, text, **metadata, &block|
    it what, **metadata do
      post = instance_exec(&block)
      visit post.url
      expect(page).to have_css("#post_#{post.post_number} .cooked", text: text)
      file = "#{what.downcase.gsub(/[^a-z]+/, "-")}.png"
      FileUtils.mkdir_p(folder)
      # A screenshot takes in the window alone, so the window has to be as tall as the page.
      resize_window(height: page.evaluate_script("document.documentElement.scrollHeight")) do
        page.driver.save_screenshot(File.join(folder, file))
      end
      keep.call(file, what)
    end
  end

  picture("offered", "Patch file") { arrive(single) }

  picture("offered, on a phone", "Patch file", mobile: true) do
    arrive(FixtureEmail.raw(:sent_long_line))
  end

  picture("offered, with another author than its sender", "Author: Zoë Example") do
    arrive(FixtureEmail.raw(:other_author))
  end

  picture("offered, with no name for its author", "Patch file") do
    arrive(single.gsub("Ada Example <ada@example.com>", "ada@example.com"))
  end

  picture("offered, with control characters, and text that runs the other way", "U+202E") do
    arrive(single.sub("+  \"Hello", "+  \"\e‮Hello"))
  end

  picture("offered, with markup in its message", "Write *markup*") do
    arrive(FixtureEmail.raw(:markup))
  end

  picture("shown, where the forum serves no patch files", "Author: Ada Example") do
    SiteSetting.git_patches_serve_files = false
    arrive(single)
  end

  picture("too long to show", "too long to show") do
    arrive(single.sub("-- \n") { "#{"+#{"a" * 79}\n" * 2_000}-- \n" })
  end

  picture("with text that an admin added", "Applied, thank you.") do
    arrive(single).tap { |post| post.revise(admin, raw: "#{post.raw}\n\nApplied, thank you.") }
  end

  picture("a binary file", "GIT binary patch") { arrive(FixtureEmail.raw(:sent_binary)) }

  {
    "its message has an escape" => [
      "characters that a terminal",
      ->(raw) { raw.sub("A greeting", "A\e") },
    ],
    "its message isn't UTF-8" => [
      "isn't all UTF-8",
      ->(raw) { raw.b.sub("A greeting".b) { "A \xE9".b } },
    ],
  }.each do |why, (reason, change)|
    picture("not offered, because #{why}", reason) { arrive(change.call(single)) }
  end

  picture("not offered, because Discourse may have changed it", "git send-email --transfer") do
    Email::Receiver.new(FixtureEmail.raw(:sent_utf8)).process!
  end

  picture("with the plugin off", "Greet by name") do
    arrive(single).tap { SiteSetting.git_patches_enabled = false }
  end

  picture("an answer to a patch, which is no patch", "Looks good to me") do
    arrive(FixtureEmail.raw(:reply))
  end
end
