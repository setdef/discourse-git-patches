# frozen_string_literal: true

require "open3"

# The pages of a built documentation site, compared with those that it should have: in
# the folder of each version, a page for each Markdown file that the version has, and one
# for its license, and no page of anything else, such as code.
class SitePages
  # Markdown files for AI agents, which the settings leave out of the site.
  INSTRUCTIONS = %w[AGENTS.md CLAUDE.md].freeze

  # site: the folder that the site was built into.
  # root: the folder of the repository that it was built from.
  def initialize(site, root:)
    @site = site
    @root = root
  end

  # Returns a line for each page that the folder of a version lacks, or mustn't have.
  def faults
    folders = %w[trunk latest] | Dir.children(@site).grep(/\Av\d/)
    folders.flat_map { |folder| faults_in(folder) }
  end

  private

  def faults_in(folder)
    expected = pages_at(ref_of(folder))
    built = built_in(File.join(@site, folder))
    (built - expected).map { |page| "#{folder}/#{page} mustn't be on the site" } +
      (expected - built).map { |page| "#{folder}/#{page} is missing" }
  end

  # The commit whose files the folder of a version has the pages of, as RDoculous
  # chooses it for versions "minor".
  def ref_of(folder)
    return "HEAD" if folder == "trunk"
    minor = folder == "latest" ? "" : "#{folder.delete_prefix("v")}."
    newest =
      releases
        .select { |version| version.to_s.start_with?(minor) }
        .max_by { |version| [version.prerelease? ? 0 : 1, version] }
    newest ? "v#{newest}" : "HEAD"
  end

  def releases
    versions = git("tag", "--list", "v*").lines(chomp: true).map { |tag| tag.delete_prefix("v") }
    versions
      .select { |version| Gem::Version.correct?(version) }
      .map { |version| Gem::Version.new(version) }
  end

  # RDoculous names the page of a file after its path, with underscores for the dots.
  def pages_at(ref)
    files = git("ls-tree", "-r", "-z", "--name-only", ref).split("\0")
    sources = files.grep(/\.md\z/) - INSTRUCTIONS
    sources.map { |path| "#{path.tr(".", "_")}.html" } << "LICENSE.html"
  end

  # Leaves out the list of a folder's pages, and the copies of files that pages link to,
  # but for the license: RDoculous before 0.12.0 has it as a file, and no page of it.
  def built_in(folder)
    pages =
      Dir.glob("**/*.html", base: folder).reject { |page| File.basename(page) == "index.html" }
    pages |= ["LICENSE.html"] if File.file?(File.join(folder, "LICENSE"))
    pages
  end

  def git(*arguments)
    output, complaint, status = Open3.capture3("git", "-C", @root, *arguments)
    raise "git #{arguments.first} failed: #{complaint}" unless status.success?
    output
  end
end
