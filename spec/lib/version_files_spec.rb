# frozen_string_literal: true

require_relative "repository_files"
require_relative "version_files"

RSpec.describe VersionFiles do
  files = RepositoryFiles.matching("**/*")
  # Cutter doesn't write a version through a symbolic link.
  files.reject! { |path, _bytes| File.symlink?(File.join(RepositoryFiles::ROOT, path)) }

  it "finds nothing in this repository that would stop the next release" do
    problems = described_class.new(files.fetch(VersionFiles::SETTINGS), files).problems
    expect(problems).to be_empty, problems.join("\n\n")
  end

  def problems(files, *entries)
    described_class.new(YAML.dump("version-files" => entries), files).problems
  end

  def entry(path, before: "clone -b v", after: " URL", **more)
    { "path" => path, "before" => before, "after" => after, **more.transform_keys(&:to_s) }
  end

  it "passes a commit that states a higher version in every file" do
    files = { "a.md" => "clone -b v9.0.0 URL\n", "b.rb" => "# version: 9.0.0\r\n" }
    header = entry("b.rb", before: "# version: ", after: "")
    expect(problems(files, entry("a.md"), header)).to eq([])
  end

  it "takes the version from the first line that fits" do
    files = { "a.md" => "clone -b v1.0.0 URL\nclone -b v0.1.0 URL\n", "b" => "clone -b v1.0.0 URL" }
    expect(problems(files, entry("a.md"), entry("b"))).to eq([])
  end

  it "says which file lost its line, what the line needs, and what would happen" do
    ["clone --depth 1 -b v1.0.0 URL", "clone -b v1.0.0 --depth 1 URL"].each do |edited|
      found =
        problems({ "a.md" => edited, "b" => "clone -b v1.0.0 URL" }, entry("a.md"), entry("b"))
      expect(found.size).to eq(1)
      expect(found.first).to include("a.md", "`clone -b v1.0.0 URL`", "next release would stop")
    end
  end

  it "says where the version has to end its line, and what the line is below" do
    header = entry("p", before: "# version: ", after: "", below: "# name")
    found = problems({ "p" => "# name\n# version: 1.0.0 \n" }, header)
    expect(found.first).to include(
      "`# version: 1.2.3` at the end of a line",
      "starts with `# name`",
    )
  end

  it "says which listed file is gone" do
    expect(problems({}, entry("a.md")).first).to include(
      "a.md",
      "no ordinary file that Git tracks is there",
    )
  end

  it "says which file states a version that Cutter can't compare" do
    %w[1.02.0 1.0.0-rc.1].each do |version|
      found = problems({ "a" => "clone -b v#{version} URL" }, entry("a"))
      expect(found.first).to include("a states #{version}", "next release would stop")
    end
  end

  it "shows each file's line when they state different versions" do
    files = { "a" => "clone -b v1.0.1 URL", "b" => "clone -b v1.0.0 URL" }
    found = problems(files, entry("a"), entry("b"))
    expect(found.first).to include("a: `clone -b v1.0.1 URL`", "b: `clone -b v1.0.0 URL`")
  end

  it "covers a file that is listed with one of Cutter's kinds" do
    files = {
      "v.rb" => 'VERSION = "1.0.0"',
      "s.gemspec" => ".version = '1.0.0'",
      "package.json" => '{"version": "1.0.0"}',
      "Cargo.toml" => "[package]\nversion = \"1.0.0\"\n",
      "pyproject.toml" => "[project]\nversion = \"1.0.0\"\n",
      "Gemfile.lock" => "    it (1.0.0)\nCHECKSUMS\n  it (1.0.0)\n",
      "Cargo.lock" => "name = \"it\"\nversion = \"1.0.0\"\n",
      "uv.lock" => "name = \"it-x\"\nversion = \"1.0.0\"\n",
      "package-lock.json" => "{\n \"version\": \"1.0.0\",\n \"\": {\n  \"version\": \"1.0.0\"\n }}",
    }
    kinds = %w[version.rb gemspec package.json Cargo.toml pyproject.toml]
    paths = %w[v.rb s.gemspec package.json Cargo.toml pyproject.toml]
    entries = paths.zip(kinds).map { |path, kind| { "path" => path, "kind" => kind } }
    { "Gemfile.lock" => "it", "Cargo.lock" => "it", "uv.lock" => "It_X" }.each do |kind, name|
      entries << { "path" => kind, "kind" => kind, "name" => name }
    end
    entries << { "path" => "package-lock.json", "kind" => "package-lock.json" }
    expect(problems(files, *entries)).to eq([])
    expect(problems(files.transform_values { "" }, *entries).size).to eq(11)
  end

  it "looks in a section no further than the next one, and in all of an older Gemfile.lock" do
    toml = "[package]\nname = 'a'\n[dependencies]\nversion = \"1.0.0\"\n"
    cargo = { "path" => "Cargo.toml", "kind" => "Cargo.toml" }
    expect(problems({ "Cargo.toml" => toml }, cargo).size).to eq(1)
    expect(problems({ "Cargo.toml" => "" }, cargo).size).to eq(1)
    lock = { "path" => "Gemfile.lock", "kind" => "Gemfile.lock", "name" => "it" }
    expect(problems({ "Gemfile.lock" => "    it (1.0.0)\n" }, lock)).to eq([])
  end

  it "says which entry of the list Cutter can't use" do
    unusable = [
      "a",
      { "path" => "a" },
      { "before" => "v", "after" => "" },
      entry("a", extra: "x"),
      entry("a", below: ""),
      entry("a", before: "v\n"),
      entry("a", before: 1),
      { "path" => "a", "kind" => "VERSION" },
      { "path" => "a", "kind" => "Cargo.lock" },
    ]
    found = problems({}, *unusable)
    expect(found.size).to eq(unusable.size)
    expect(found.first).to include("Entry 1", ".config/cutter.yml", "next release would stop")
  end

  it "says when there is no list to read" do
    {
      "" => "no list",
      "version-file: []" => "no list",
      "- a" => "no list",
      "a: [" => "can't read",
    }.each do |text, said|
      expect(described_class.new(text, {}).problems.join).to include(said, ".config/cutter.yml")
    end
  end
end
