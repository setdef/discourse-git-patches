# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require_relative "git_clone"
require_relative "../../rakelib/site_pages"

RSpec.describe SitePages do
  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      example.run
    end
  end

  let(:project) { File.join(@folder, "project") }
  let(:site) { File.join(@folder, "site") }
  let(:clone) do
    FileUtils.mkdir_p(project)
    GitClone.new(project)
  end
  let(:first) { %w[README.md LICENSE docs/how-to.md AGENTS.md CLAUDE.md Gemfile] }
  let(:pages) { %w[README_md.html LICENSE.html docs/how-to_md.html] }
  let(:everywhere) { { "trunk" => pages, "latest" => pages, "v1.0" => pages } }

  def write(folder, paths)
    paths.each do |path|
      FileUtils.mkdir_p(File.dirname(File.join(folder, path)))
      File.write(File.join(folder, path), "")
    end
  end

  def commit(paths, tag: nil)
    write(project, paths)
    clone.git("add", "-A")
    clone.git("commit", "-q", "-m", "Add")
    clone.git("tag", tag) if tag
  end

  def faults(built)
    FileUtils.mkdir_p(site)
    built.each { |folder, paths| write(File.join(site, folder), paths) }
    described_class.new(site, root: project).faults
  end

  it "finds no fault in a page for each Markdown file of the docs, and for the license" do
    commit(first, tag: "v1.0.0")
    others = %w[index.html docs/index.html .github/a.html spec/a_spec.rb]
    expect(faults(everywhere.transform_values { it + others })).to eq([])
  end

  it "finds the pages of code, and the pages that are missing" do
    commit(first, tag: "v1.0.0")
    wrong = %w[README_md.html LICENSE.html Gemfile.html]
    expect(faults(everywhere.merge("v1.0" => wrong))).to eq(
      ["v1.0/Gemfile.html mustn't be on the site", "v1.0/docs/how-to_md.html is missing"],
    )
  end

  it "takes the license as a file, as RDoculous before 0.12.0 has it" do
    commit(first, tag: "v1.0.0")
    copied = %w[README_md.html LICENSE docs/how-to_md.html]
    expect(faults(everywhere.transform_values { copied })).to eq([])
  end

  it "expects in each folder the pages of the version that the folder is for" do
    commit(first, tag: "v1.0.0")
    commit(%w[docs/fix.md], tag: "v1.0.1")
    commit(%w[docs/next.md], tag: "v2.0.0.rc1")
    commit(%w[docs/trunk.md], tag: "vnext")
    fixed = pages + %w[docs/fix_md.html]
    rc = fixed + %w[docs/next_md.html]
    built = { "trunk" => rc + %w[docs/trunk_md.html], "latest" => fixed }
    expect(faults(built.merge("v1.0" => fixed, "v2.0" => rc))).to eq([])
  end

  it "expects the pages of the commit in latest/ before there is a release" do
    commit(first)
    expect(faults(everywhere.slice("trunk", "latest"))).to eq([])
  end

  it "misses every page of a folder that the site lacks" do
    commit(first)
    expect(faults("trunk" => pages).size).to eq(3)
  end

  it "fails when Git does" do
    FileUtils.mkdir_p(project)
    expect { faults({}) }.to raise_error(RuntimeError, /\Agit ls-tree failed/)
  end
end
