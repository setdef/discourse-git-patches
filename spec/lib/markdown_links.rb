# frozen_string_literal: true

require_relative "repository_files"

# The links of a Markdown file to files and headings of this repository.
class MarkdownLinks
  # A link to another file here, as a page on GitHub.
  SITE = "https://github.com/setdef/discourse-git-patches/blob/trunk/"
  FENCED = /^ *(`{3,}|~{3,}).*?^ *\1`*$/m
  LINK = /\]\(([^)\s]+)\)|href=['"]([^'"]+)['"]/
  ELSEWHERE = /\A[a-z]+:/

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

  def all
    links = @text.gsub(FENCED, "").scan(LINK).map { |found| found.compact.first }
    links.map { |link| link.delete_prefix(SITE) }.grep_v(ELSEWHERE)
  end

  # Returns the links that lead to nothing.
  def broken = all.reject { |link| leads_somewhere?(link) }

  private

  def leads_somewhere?(link)
    to, _hash, anchor = link.partition("#")
    path = to.empty? ? @path : path_of(to)
    return folder?(path) if anchor.empty?
    @files.key?(path) && self.class.anchors_in(@files[path]).include?(anchor)
  end

  def path_of(link)
    folder = @files.key?(link) && @path.end_with?(".yml") ? "." : File.dirname(@path)
    File.expand_path(File.join("/", folder, link)).delete_prefix("/")
  end

  # Whether there is such a file, or a folder of files.
  def folder?(path) = @files.keys.any? { |file| file == path || file.start_with?("#{path}/") }
end
