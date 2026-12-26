# frozen_string_literal: true

require_relative "markdown_links"

RSpec.describe "The files of this repository" do # rubocop:disable RSpec/DescribeClass
  files =
    RepositoryFiles.matching("**/*").transform_values { |bytes| bytes.force_encoding("UTF-8") }
  linking = files.select { |path, _text| path.match?(/\.md\z|locales.*\.yml\z/) }

  # A domain that nobody's address can be at, and the forum that takes this project's email.
  reserved = /(?:\A|\.)(?:example(?:\.(?:com|net|org))?|invalid|test)\z|\Aforum\.setdef\.com\z/i
  address = /[\w.+-]+@((?:[\w-]+\.)+[a-z]{2,})\b/i
  home = %r{/(?:Users|home)/\w+|\b[A-Z]:\\+Users\\+\w+}

  linking.each do |path, text|
    it("has links in #{path} that lead somewhere") do
      expect(MarkdownLinks.new(path, text, files).broken).to eq([])
    end
  end

  it "has links to check" do
    links = linking.flat_map { |path, text| MarkdownLinks.new(path, text, files).all }
    expect(links.size).to be > 50
    expect(linking.keys).to include("README.md", "docs/upgrade.md", "config/locales/server.en.yml")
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

  it "knows an address, and a home folder, when it sees one" do
    domains = %w[pots.io notexample.com].map { |domain| "ivo@#{domain}"[address, 1] }
    expect(domains.grep(reserved)).to eq([])
    folders = %w[Users/ home/].map { |parent| "/#{parent}ivo" }
    expect([*folders, "C:\\Users\\".delete(" ") + "ivo"]).to all(match(home))
  end
end
