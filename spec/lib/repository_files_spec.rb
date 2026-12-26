# frozen_string_literal: true

require "fileutils"
require "open3"
require "tmpdir"
require_relative "git_clone"
require_relative "repository_files"

RSpec.describe RepositoryFiles do
  around { |example| Dir.mktmpdir { |folder| (@root = folder) && example.run } }

  def add(path, text = path)
    file = File.join(@root, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, text)
  end

  def git(*arguments)
    Open3.capture2e(GitClone::ENVIRONMENT, "git", *arguments, chdir: @root)
  end

  def paths(pattern = "**/*") = described_class.matching(pattern, root: @root).keys.sort

  before do
    add(".gitignore", "/tmp\nnode_modules\n")
    add("lib/a.rb", "a")
    add(".config/b.yml")
  end

  describe "in a Git repository" do
    before do
      git("init", "-q")
      git("add", "-A")
    end

    it "takes the files that Git tracks, and no others in the folder" do
      add(".idea/workspace.xml")
      add("copy/lib/a.rb")
      add("draft.md")
      expect(paths).to eq(%w[.config/b.yml .gitignore lib/a.rb])
    end

    it "takes a tracked file as it is in the folder, and leaves out a deleted one" do
      add("lib/a.rb", "changed")
      File.delete(File.join(@root, ".config/b.yml"))
      expect(described_class.matching("**/*", root: @root)).to include("lib/a.rb" => "changed")
      expect(paths).to eq(%w[.gitignore lib/a.rb])
    end

    it "takes those that match the pattern, with its alternatives" do
      expect(paths("{lib/*,.gitignore}")).to eq(%w[.gitignore lib/a.rb])
    end
  end

  describe "where Git lists none" do
    before do
      add("tmp/c")
      add("lib/tmp/d")
      add("lib/node_modules/e")
      add("vendor/bundle/f")
      add(".git", "gitdir: #{File.join(@root, "nowhere")}\n")
    end

    it "takes the folder's files, but for those that .gitignore lists" do
      expect(paths).to eq(%w[.config/b.yml .gitignore lib/a.rb lib/tmp/d])
    end
  end
end
