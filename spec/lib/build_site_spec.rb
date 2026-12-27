# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require "yaml"
require_relative "git_clone"
require_relative "repository_files"

RSpec.describe "bin/build-site" do # rubocop:disable RSpec/DescribeClass
  let(:root) { RepositoryFiles::ROOT }
  let(:copied) do
    %w[
      bin/build-site
      rakelib/site_pages.rb
      .config/rdoculous/config.kdl
      .config/rdoculous/Dockerfile
      LICENSE
    ]
  end

  # Stands in for podman and docker. It logs what it is told to do, and what each run is
  # given to build. As the site, it gives back what it was given, and an empty file for
  # each line of the file pages, beside the log. The run whose number it is told fails.
  let(:engine) { <<~'RUBY' }
    require "fileutils"
    log, failing, *arguments = ARGV
    File.write(log, "#{arguments.join(" ")}\n", mode: "a")
    exit unless arguments.first == "run"
    input = arguments[arguments.index("-v") + 1].delete_suffix(":/input:ro")
    links = File.read(File.join(input, "config.kdl")).include?("\ncheck-links #false\n") ? "un" : ""
    heads = IO.popen(["git", "bundle", "list-heads", "repo.bundle"], chdir: input, &:read)
    refs = heads.lines(chomp: true).map { _1.split.last }.sort.join(",")
    File.write(log, "built #{refs} links #{links}checked\n", mode: "a")
    $stdout.binmode
    pages = File.readlines(File.join(File.dirname(log), "pages"), chomp: true)
    Dir.chdir(input) do
      pages.each do |page|
        FileUtils.mkdir_p(File.dirname(page))
        File.write(page, "")
      end
      system("tar", "-cf", "-", "config.kdl", "repo.bundle", *pages)
    end
    exit File.read(log).scan(/^run /).size == failing.to_i ? 1 : 0
  RUBY

  around do |example|
    Dir.mktmpdir do |folder|
      @folder = folder
      example.run
    end
  end

  let(:project) { File.join(@folder, "project") }
  let(:log) { File.join(@folder, "log") }
  let(:repository) do
    copied.each do |path|
      FileUtils.mkdir_p(File.dirname(File.join(project, path)))
      FileUtils.cp(File.join(root, path), File.join(project, path))
    end
    clone = GitClone.new(project)
    clone.git("add", "-A")
    clone.git("commit", "-q", "-m", "Build the site")
    clone.git("tag", "v1.0.0")
    clone
  end

  # The pages of the test's repository, which has no Markdown file.
  let(:pages) { %w[trunk/LICENSE.html latest/LICENSE.html v1.0/LICENSE.html] }

  before { File.write(File.join(@folder, "engine.rb"), engine) }

  def build(*options, failing: 0)
    File.write(File.join(@folder, "pages"), pages.join("\n"))
    repository
    fake = [RbConfig.ruby, File.join(@folder, "engine.rb"), log, failing.to_s]
    Open3.capture3(RbConfig.ruby, File.join(project, "bin/build-site"), *options, *fake)
  end

  def built(path) = File.join(project, "tmp/site", path)

  let(:release) do
    File.read(File.join(root, ".config/rdoculous/Dockerfile"))[/^ARG VERSION=(.+)$/, 1]
  end

  it "builds in an image with the release of RDoculous that the Dockerfile gives" do
    build
    expect(release).to match(/\A\d+\.\d+\.\d+\z/)
    expect(File.readlines(log).first).to include("build ", "--build-arg VERSION=#{release} ")
  end

  it "builds with another release of RDoculous when it's told one" do
    _output, complaint, status = build("--rdoculous=9.8.7")
    expect(status.exitstatus).to eq(0), complaint
    expect(File.readlines(log).first).to include("build ", "--build-arg VERSION=9.8.7 ")
  end

  it "builds the settings as they are, from a bundle of the commit and every tag" do
    _output, complaint, status = build
    expect(status.exitstatus).to eq(0), complaint
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    expect(File.read(built("config.kdl"))).to eq(settings)
    heads = repository.git("bundle", "list-heads", built("repo.bundle"))
    expect(heads).to include("HEAD", "refs/tags/v1.0.0")
  end

  describe "when the site has a page of code, and lacks a page of the docs" do
    let(:pages) { %w[trunk/LICENSE.html latest/LICENSE.html v1.0/Gemfile.html] }

    it "fails, and names them" do
      _output, complaint, status = build
      expect(complaint).to end_with(<<~TEXT)
        The site has the wrong pages:
        v1.0/Gemfile.html mustn't be on the site
        v1.0/LICENSE.html is missing
      TEXT
      expect(status.exitstatus).to eq(1)
    end
  end

  it "keeps the docs of each minor version from 1.0 on, and of trunk, each in a folder" do
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    expect(settings.lines(chomp: true)).to include(
      'versions "minor"',
      'oldest-version "1.0.0"',
      'root "index"',
    )
  end

  # The published settings can't check links, so a build of the commit alone does.
  it "checks the links of the commit's pages, and then builds with the settings as they are" do
    build
    built = File.readlines(log, chomp: true).grep(/^built /)
    expect(built).to eq(["built HEAD links checked", "built HEAD,refs/tags/v1.0.0 links unchecked"])
  end

  it "fails when a link of the commit's pages leads nowhere" do
    _output, complaint, status = build(failing: 1)
    expect(complaint).to end_with("The pages of the commit didn't build\n")
    expect(status.exitstatus).to eq(1)
  end

  it "fails when the build fails" do
    _output, complaint, status = build(failing: 2)
    expect(complaint).to end_with("The site didn't build\n")
    expect(status.exitstatus).to eq(1)
  end

  it "stops when the Dockerfile doesn't give the release of RDoculous" do
    repository
    File.write(File.join(project, ".config/rdoculous/Dockerfile"), "ARG VERSION\n")
    _output, complaint, status = build
    expect(complaint).to include("doesn't give the release of RDoculous")
    expect(status.exitstatus).to eq(1)
  end

  it "has search engines list the address that the README links to" do
    main = "https://dgpatches.setdef.com/docs/"
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    expect(settings).to include(%(\ncanonical-root "#{main}"\n))
    expect(File.read(File.join(root, "README.md"))).to include("](#{main})")
  end

  # RDoculous puts a page in a folder, which the sidebar shows closed, when the page is
  # deeper than the folders written in full at the start of its section's path.
  it "has no page of the documentation in a closed folder of the sidebar" do
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    sections = settings.scan(/^section "[^"]+" path="([^"]+)"/).flatten
    left_out = settings.scan(/^(?:hide|exclude) (.+)$/).join(" ").scan(/"([^"]+)"/).flatten
    pages = RepositoryFiles.matching("{*,docs/**/*}.md", root: root).keys
    pages.reject! { |page| left_out.any? { |path| "#{page}/".start_with?("#{path}/") } }
    flags = File::FNM_PATHNAME | File::FNM_EXTGLOB
    in_folders =
      pages.reject do |page|
        section = sections.find { |path| File.fnmatch?(path, page, flags) }.to_s
        page.count("/") <= section[%r!\A[^*?\[{\\]*/!].to_s.count("/")
      end
    expect(pages).to include("README.md", "docs/check-senders.md")
    expect(in_folders).to eq([])
  end

  it "has a section for each heading of the how-to guides, with the pages listed there" do
    index = File.read(File.join(root, "docs/how-to/README.md"))
    settings = File.read(File.join(root, ".config/rdoculous/config.kdl"))
    headings = index.split(/^## /).drop(1)
    sections = settings.scan(/^section "([^"]+)" path="([^"]+)"/).to_h
    expect(sections.keys & headings.map { |text| text.lines.first.chomp }).to have_attributes(
      size: 5,
    )
    headings.each do |text|
      listed = text.scan(/^- \[[^\]]+\]\(([^)]+)\)/).flatten
      # Not File.expand_path, which puts a drive letter before the path on Windows.
      paths = listed.map { |link| Pathname("/docs/how-to").join(link).cleanpath.to_s[1..] }
      pattern = sections.fetch(text.lines.first.chomp)
      expect(paths).to all(satisfy { |path| File.fnmatch?(pattern, path, File::FNM_EXTGLOB) })
      expect(pattern.count(",") + 1).to eq(paths.size)
    end
  end
end

RSpec.describe "The workflows of the documentation site" do # rubocop:disable RSpec/DescribeClass
  def workflow(name)
    YAML.safe_load_file(File.join(RepositoryFiles::ROOT, ".github/workflows", name))
  end

  let(:jobs) { workflow("ci.yml")["jobs"] }

  it "has CI build the site before it releases" do
    expect(jobs["site"]["steps"].last["run"]).to eq("ruby bin/build-site")
    expect(jobs["release"]["needs"]).to include("site")
  end

  it "has CI start the publishing after a release, without failing CI's run" do
    expect(jobs["docs"]["needs"]).to eq("release")
    expect(jobs["docs"]["if"]).to include("needs.release.outputs.published == 'true'")
    expect(jobs["docs"]["continue-on-error"]).to be(true)
    expect(jobs["docs"]["steps"].first["run"]).to start_with(
      "gh workflow run docs.yml --ref trunk ",
    )
  end

  it "publishes in a workflow that the build cop doesn't follow" do
    expect(
      File.read(File.join(RepositoryFiles::ROOT, ".github/workflows/build-cop.yml")),
    ).to include("workflows: [CI]\n")
    deploys = jobs.values.flat_map { it["steps"].to_a }.filter_map { it["uses"] }
    expect(deploys.grep(/deploy-pages/)).to eq([])
    expect(publishing.dig("deploy", "steps").first["uses"]).to start_with("actions/deploy-pages@")
  end

  let(:publishing) { workflow("docs.yml")["jobs"] }

  # The run's token can't change a workflow, so the release of RDoculous has to come
  # from a file that it can change: the Dockerfile of the run's commit.
  it "publishes the default branch with the RDoculous of the run's commit" do
    steps = publishing.dig("build", "steps")
    expect(steps.first["with"]).to include(
      "ref" => "${{ github.event.repository.default_branch }}",
      "fetch-depth" => 0,
    )
    script = steps.filter_map { it["run"] }.join
    expect(script).to include('git show "$GITHUB_SHA:.config/rdoculous/Dockerfile" |')
    expect(script).to include("/opt/rdoculous/rdoculous build ")
    expect(publishing.to_s).not_to include("RDoculous/")
  end

  it "lets only the job that runs no program of the repository publish" do
    writers = publishing.select { |_name, job| job["permissions"].value?("write") }
    expect(writers.keys).to eq(["deploy"])
    expect(publishing.dig("deploy", "needs")).to eq("build")
    expect(publishing.dig("deploy", "environment", "name")).to eq("github-pages")
    expect(publishing.dig("deploy", "steps").filter_map { it["run"] }).to eq([])
  end
end
