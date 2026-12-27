# frozen_string_literal: true

require_relative "repository_files"

# The links of a Markdown file to files and headings of this repository.
class MarkdownLinks
  # A link to another file here, as a page on GitHub.
  SITE = "https://github.com/setdef/discourse-git-patches/blob/trunk/"
  FENCED = /^ *(`{3,}|~{3,}).*?^ *\1`*$/m
  LINK = /\]\(([^)\s]+)\)|href=['"]([^'"]+)['"]/
  ELSEWHERE = /\A[a-z]+:/

  # An address of a file here that leads to the same text for good: at a release's tag, or
  # at a commit.
  FIXED =
    %r{\Ahttps://github\.com/setdef/discourse-git-patches/(?:blob|tree)/(?:v\d+\.\d+\.\d+|\h{40})/}

  # This repository, and the sites that show its newest release.
  HERE =
    %r{\Ahttps://(?:github\.com/setdef/discourse-git-patches/(?:blob|tree|raw)|dgpatches\.setdef\.com|setdef\.github\.io)/}

  # Returns the anchors that GitHub makes of the headings in the text.
  def self.anchors_in(text)
    seen = Hash.new(-1)
    text
      .gsub(FENCED, "")
      .scan(/^\#{1,6} +(.+?) *$/)
      .map do |(heading)|
        anchor =
          heading
            .gsub(/\[([^\]]*)\]\([^)]*\)/, '\1')
            .downcase
            .gsub(/[^\p{Word}\- ]/, "")
            .tr(" ", "-")
        (seen[anchor] += 1).zero? ? anchor : "#{anchor}-#{seen[anchor]}"
      end
  end

  # path: the file's, from the root.
  # text: what is in it.
  # files: the text of every file, by path.
  def initialize(path, text, files)
    @path = path
    @text = text
    @files = files
  end

  def all = links.map { |link| link.delete_prefix(SITE) }.grep_v(ELSEWHERE)

  # Returns the links to files of this repository that lead to another text once a
  # commit changes the file.
  def moving
    links.reject { |link| link.match?(FIXED) || (link.match?(ELSEWHERE) && !link.match?(HERE)) }
  end

  # Returns the links that lead to nothing.
  def broken = all.reject { |link| leads_somewhere?(link) }

  private

  def links = @text.gsub(FENCED, "").scan(LINK).map { |found| found.compact.first }

  def leads_somewhere?(link)
    to, _hash, anchor = link.partition("#")
    path = to.empty? ? @path : path_of(to)
    return @files.key?(path) || page_of_folder?(path) if anchor.empty?
    @files.key?(path) && self.class.anchors_in(@files[path]).include?(anchor)
  end

  def path_of(link)
    folder = @files.key?(link) && @path.end_with?(".yml") ? "." : File.dirname(@path)
    # Not File.expand_path, which puts a drive letter before the path on Windows.
    Pathname.new("/").join(folder, link).cleanpath.to_s.delete_prefix("/")
  end

  # Whether the folder has a README, which is the page that a link to the folder leads to.
  def page_of_folder?(path) = @files.key?([path, "README.md"].reject(&:empty?).join("/"))
end
