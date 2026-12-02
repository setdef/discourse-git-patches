# frozen_string_literal: true

# The files of this repository, but for those that .gitignore lists.
module RepositoryFiles
  ROOT = File.expand_path("../..", __dir__)

  # Each is a name, or a path from the root after a slash.
  IGNORED = [
    *File.readlines(File.join(ROOT, ".gitignore"), chomp: true),
    "/.git",
    "/vendor/bundle",
  ].freeze

  # Returns the bytes of each file that matches the pattern, by its path from the root.
  def self.matching(pattern)
    Dir
      .glob(pattern, File::FNM_DOTMATCH, base: ROOT)
      .reject { |path| ignored?(path) || File.directory?(File.join(ROOT, path)) }
      .to_h { |path| [path, File.binread(File.join(ROOT, path))] }
  end

  def self.ignored?(path)
    IGNORED.any? do |entry|
      rooted = entry.start_with?("/")
      rooted ? "/#{path}/".start_with?("#{entry}/") : path.split("/").include?(entry)
    end
  end
  private_class_method :ignored?
end
