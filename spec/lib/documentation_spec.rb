# frozen_string_literal: true

require "yaml"
require_relative "markdown_links"

RSpec.describe "The files of this repository" do # rubocop:disable RSpec/DescribeClass
  # Read once, as examples are made from them too, and frozen, as the examples share them.
  def self.files
    @files ||=
      RepositoryFiles
        .matching("**/*")
        .transform_values { |bytes| bytes.force_encoding("UTF-8").freeze }
        .freeze
  end

  def self.linking = files.select { |path, _text| path.match?(/\.md\z|locales.*\.yml\z/) }

  let(:files) { self.class.files }
  # A domain that nobody's address can be at, and the forum that takes this project's email.
  let(:reserved) do
    /(?:\A|\.)(?:example(?:\.(?:com|net|org))?|invalid|test)\z|\Aforum\.setdef\.com\z/i
  end
  let(:address) { /[\w.+-]+@((?:[\w-]+\.)+[a-z]{2,})\b/i }
  let(:home) { %r{/(?:Users|home)/\w+|\b[A-Z]:\\+Users\\+\w+} }

  linking.each do |path, text|
    it("has links in #{path} that lead somewhere") do
      expect(MarkdownLinks.new(path, text, files).broken).to eq([])
    end
  end

  it "has links to check" do
    linking = self.class.linking
    links = linking.flat_map { |path, text| MarkdownLinks.new(path, text, files).all }
    expect(links.size).to be > 50
    expect(linking.keys).to include(
      "README.md",
      "docs/how-to/upgrade.md",
      "config/locales/server.en.yml",
    )
  end

  # A release dates the entries under Unreleased as they are, and nobody may edit them after.
  it "has links in the changelog that lead to a page as it was, and never follow a branch" do
    expect(MarkdownLinks.new("CHANGELOG.md", files["CHANGELOG.md"], files).moving).to eq([])
  end

  it "knows a link that follows a branch" do
    here = "https://github.com/setdef/discourse-git-patches/blob"
    fixed = ["#{here}/v0.2.1/docs/a.md#b", "#{here}/#{"0a" * 20}/docs/a.md", "https://example.com"]
    moving = [
      "docs/a.md#b",
      "#b",
      "#{here}/trunk/docs/a.md",
      "#{here}/v0.2/docs/a.md",
      "https://dgpatches.setdef.com/docs/",
    ]
    page = [*fixed, *moving].map { |link| "[x](#{link})" }.join(" ")
    expect(MarkdownLinks.new("a.md", page, {}).moving).to eq(moving)
  end

  %w[tutorials how-to reference explanation].each do |kind|
    it "lists each page in docs/#{kind} on that folder's index page" do
      pages =
        files.keys.filter_map { |path| path[%r{\Adocs/#{kind}/(.+\.md)\z}, 1] } - ["README.md"]
      index = MarkdownLinks.new("", files["docs/#{kind}/README.md"], files).all
      expect(pages).not_to be_empty
      expect(index).to include(*pages)
      expect(files["docs/README.md"]).to include("](#{kind}/README.md)")
    end
  end

  # The messages without their tags and the names that are put into them.
  it "has every message of the plugin in the reference" do
    reference = files.filter_map { |path, text| text if path.start_with?("docs/reference/") }.join
    english = YAML.safe_load(files["config/locales/server.en.yml"])["en"]
    messages =
      leaves(english).map { |text| text.gsub(/<[^>]*>/, "").gsub(/{{setting:(\w+)}}/, '`\1`') }
    parts =
      messages.flat_map { |text| text.split(/%{\w+}/).filter_map { |part| part[/\w.*[\w:.]/] } }
    expect(parts.size).to be > 15
    expect(parts.reject { |part| reference.include?(part) }).to eq([])
  end

  # YAML goes by the spaces before the line that an admin copies, and the lines around it
  # show where it goes. The ten spaces are those of the app.yml that Discourse's setup makes.
  it "shows the plugin's line of app.yml among the lines around it, alike on each page" do
    shown =
      %w[README.md docs/how-to/accept-patches.md docs/how-to/upgrade.md].map do |path|
        indent, block = files[path].delete("\r").match(/^( *)```yaml\n(.*?)^\1```$/m).captures
        block.gsub(/^#{indent}/, "")
      end
    expect(shown.uniq.size).to eq(1)
    commands = YAML.safe_load(shown.first).dig("hooks", "after_code", 0, "exec", "cmd")
    expect(commands.last).to start_with("git clone --branch v")
    expect(shown.first.lines.last).to start_with("#{" " * 10}- git clone")
  end

  def leaves(value) = value.is_a?(Hash) ? value.values.flat_map { leaves(it) } : [value]

  files.each do |path, text|
    it("has nobody's address, and no one's home folder, in #{path}") do
      expect(text.b.scan(address).flatten.grep_v(reserved)).to eq([])
      expect(text.b.scan(home)).to eq([])
    end
  end

  it "finds a link that leads nowhere" do
    page = "# A b-c `d`\n[x](y.md) [x](#a-b-c-d) [x](#z) [x](../q.md#e) [x](https://example.com)\n"
    found = MarkdownLinks.new("docs/a.md", page, { "docs/a.md" => page, "q.md" => "# E\n# E\n" })
    expect(found.broken).to eq(%w[y.md #z])
    expect(MarkdownLinks.anchors_in("# E\n# E\n```\n# F\n```\n")).to eq(%w[e e-1])
  end

  # The documentation site has a page for a folder that has a README, and no other, and
  # its build stops at a link that leads to no page.
  it "finds a link to a folder that has no README" do
    page = "[x](a) [x](a/) [x](b) [x](b/) [x](.) [x](..)\n"
    some = { "docs/c.md" => page, "docs/a/README.md" => "", "docs/b/d.rb" => "", "README.md" => "" }
    expect(MarkdownLinks.new("docs/c.md", page, some).broken).to eq(%w[b b/ .])
  end

  it "knows an address, and a home folder, when it sees one" do
    domains = %w[pots.io notexample.com].map { |domain| "ivo@#{domain}"[address, 1] }
    expect(domains.grep(reserved)).to eq([])
    folders = %w[Users/ home/].map { |parent| "/#{parent}ivo" }
    expect([*folders, "C:\\Users\\".delete(" ") + "ivo"]).to all(match(home))
  end
end
