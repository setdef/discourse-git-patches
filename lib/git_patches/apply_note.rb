# frozen_string_literal: true

require "cgi"
require "shellwords"

module GitPatches
  # The paragraph under a patch's post that links to its patch file and shows
  # the command that applies it.
  class ApplyNote
    def initialize(url, label:)
      @url = url
      @label = label
    end

    def command = "curl -fsSL #{Shellwords.escape(@url)} | git am"

    def to_html
      link =
        %(<a href="#{CGI.escapeHTML(@url)}" target="_blank" rel="noopener">#{CGI.escapeHTML(@label)}</a>)
      %(<p class="git-patches-apply">#{link}: <code>#{CGI.escapeHTML(command)}</code></p>)
    end
  end
end
