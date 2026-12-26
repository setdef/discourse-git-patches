# frozen_string_literal: true

require "cgi"
require "fileutils"

# Pictures in a folder, and a page there that shows them all, index.html.
class PictureGallery
  HEAD =
    "<!doctype html>\n<meta charset=\"utf-8\">\n<title>The post of a patch</title>\n" \
      "<style>img { border: 1px solid; max-width: 100% }</style>\n"

  def initialize(folder)
    @folder = folder
    @pictures = {}
  end

  # Yields the path of a file to save the picture of what it is in, and then puts the
  # picture on the page.
  def keep(what)
    file = "#{what.downcase.gsub(/[^a-z]+/, "-")}.png"
    FileUtils.mkdir_p(@folder)
    yield File.join(@folder, file)
    @pictures[file] = what
    File.write(File.join(@folder, "index.html"), page)
  end

  private

  def page
    rows =
      @pictures.map { |file, what| "<h2>#{CGI.escapeHTML(what)}</h2>\n<img src=\"#{file}\">\n" }
    HEAD + rows.join
  end
end
