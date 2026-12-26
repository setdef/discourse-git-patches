# frozen_string_literal: true

require_relative "repository_files"
require_relative "version_files"

RSpec.describe VersionFiles do
  it "finds nothing in this repository that would stop the next release" do
    files = RepositoryFiles.matching("**/*")
    # Cutter doesn't write a version through a symbolic link.
    files.reject! { |path, _bytes| File.symlink?(File.join(RepositoryFiles::ROOT, path)) }
    problems = described_class.new(files.fetch(VersionFiles::SETTINGS), files).problems
    expect(problems).to be_empty, problems.join("\n\n")
  end

  def problems(files, *entries)
    described_class.new(YAML.dump("version-files" => entries), files).problems
  end

  def entry(path, before: "clone -b v", after: " URL")
    { "path" => path, "before" => before, "after" => after }
  end

  it "passes a commit that states a higher version, or a beta, in every file" do
    %w[9.0.0 1.1.0-beta.1].each do |version|
      files = { "a" => "clone -b v#{version} URL\n", "b" => "# version: #{version}\r\n" }
      header = entry("b", before: "# version: ", after: "")
      expect(problems(files, entry("a"), header)).to eq([])
    end
  end

  it "takes the version from the first line that fits" do
    files = { "a" => "clone -b v1.0.0 URL\nclone -b v0.1.0 URL\n", "b" => "clone -b v1.0.0 URL" }
    expect(problems(files, entry("a"), entry("b"))).to eq([])
  end

  # Cutter ends the version where the text after it first stands.
  it "finds no version where the text after it starts at the version's place" do
    expect(problems({ "a" => "v1.2.301" }, entry("a", before: "v", after: "1")).size).to eq(1)
  end

  it "says which file lost its line, what the line needs, and what would happen" do
    ["clone --depth 1 -b v1.0.0 URL", "clone -b v1.0.0 --depth 1 URL"].each do |edited|
      found =
        problems({ "a.md" => edited, "b" => "clone -b v1.0.0 URL" }, entry("a.md"), entry("b"))
      expect(found.size).to eq(1)
      expect(found.first).to include("a.md", "`clone -b v1.0.0 URL`", "next release would stop")
    end
  end

  it "says that the version has to end its line" do
    header = entry("p", before: "# version: ", after: "")
    found = problems({ "p" => "# version: 1.0.0 \n" }, header)
    expect(found.first).to include("`# version: 1.2.3` at the end of a line")
  end

  it "says which listed file is gone" do
    expect(problems({}, entry("a.md")).first).to include(
      "a.md",
      "no ordinary file that Git tracks is there",
    )
  end

  it "says which file states a version that Cutter can't compare" do
    %w[1.02.0 1.0.0-rc.1 1.0.0.pre.beta.1 1.0.0b1].each do |version|
      found = problems({ "a" => "clone -b v#{version} URL" }, entry("a"))
      expect(found.first).to include("a states #{version}", "next release would stop")
    end
  end

  it "shows each file's line when they state different versions" do
    files = { "a" => "clone -b v1.0.1 URL", "b" => "clone -b v1.0.0 URL" }
    found = problems(files, entry("a"), entry("b"))
    expect(found.first).to include("a: `clone -b v1.0.1 URL`", "b: `clone -b v1.0.0 URL`")
  end

  it "says that it doesn't know an entry of another form" do
    others = [
      "a",
      { "path" => "a" },
      { "path" => "a", "kind" => "version.rb" },
      entry("a").merge("below" => "[package]"),
      entry("a", before: 1),
      entry("a", after: " URL\n"),
    ]
    found = problems({ "a" => "clone -b v1.0.0 URL" }, entry("a"), *others)
    expect(found.size).to eq(others.size)
    expect(found.first).to include(
      "Entry 2",
      ".config/cutter.yml",
      "a form that this check doesn't know",
      "`path`, `before`, and `after`",
    )
  end

  it "says that it doesn't know a list of another form" do
    ["", "version-file: []", "- a", "version-files: a"].each do |text|
      found = described_class.new(text, {}).problems
      expect(found.join).to include(".config/cutter.yml", "a form that this check doesn't know")
    end
  end

  it "says when nobody can read the list" do
    found = described_class.new("a: [", {}).problems
    expect(found.join).to include(".config/cutter.yml", "next release would stop")
  end
end
