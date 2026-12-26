# frozen_string_literal: true

require "open3"

# The files of this repository: those that Git tracks, so that no other file in the
# folder, such as an editor's settings or another copy of the repository, is one.
module RepositoryFiles
  ROOT = File.expand_path("../..", __dir__)

  # Returns the bytes of each file that matches the pattern, by its path from the root.
  # root: the folder of the repository.
  def self.matching(pattern, root: ROOT)
    flags = File::FNM_PATHNAME | File::FNM_EXTGLOB | File::FNM_DOTMATCH
    paths(root)
      .select { |path| File.fnmatch?(pattern, path, flags) && File.file?(File.join(root, path)) }
      .to_h { |path| [path, File.binread(File.join(root, path))] }
  end

  # Returns the paths that Git tracks in the folder. Where it lists none, as in a copy
  # without the history, the folder's files are all the repository's but for those that
  # .gitignore lists.
  def self.paths(root = ROOT)
    listed, _complaint, status = Open3.capture3("git", "ls-files", "-z", chdir: root)
    status.success? && !listed.empty? ? listed.split("\0") : in_folder(root)
  end

  # Each entry of .gitignore is a name, or a path from the root after a slash.
  def self.in_folder(root)
    ignored = [
      *File.readlines(File.join(root, ".gitignore"), chomp: true),
      "/.git",
      "/vendor/bundle",
    ]
    Dir
      .glob("**/*", File::FNM_DOTMATCH, base: root)
      .reject { |path| ignored.any? { |entry| under?(path, entry) } }
  end

  def self.under?(path, entry)
    return "/#{path}/".start_with?("#{entry}/") if entry.start_with?("/")
    path.split("/").include?(entry)
  end
  private_class_method :in_folder, :under?
end
