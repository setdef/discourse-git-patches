# frozen_string_literal: true

module GitPatches
  # A post's patch as Discourse draws it under the post's text, each time it
  # cooks the post.
  class DrawnPatch
    # Returns the post's cooked HTML with its patch under it, or the reason that
    # its patch isn't offered, if it has either.
    def self.add_to(post, cooked)
      return cooked unless SiteSetting.git_patches_enabled
      "#{cooked}#{html_of(post)}"
    rescue StandardError => e
      Discourse.warn_exception(e, message: "Failed to draw a post's patch")
      cooked
    end

    # In the forum's language, not in that of whoever made Discourse cook the post.
    def self.html_of(post)
      I18n.with_locale(SiteSetting.default_locale) do
        patch = SavedPatch.of(post)
        patch ? new(post, patch).to_html : notice_of(SavedPatch.problem_of(post))
      end
    end

    def self.notice_of(problem)
      return unless problem
      text = I18n.t("git_patches.not_offered", reason: I18n.t("git_patches.problems.#{problem}"))
      %(<p class="git-patches-problem">#{CGI.escapeHTML(text)}</p>)
    end
    private_class_method :html_of, :notice_of

    def initialize(post, patch)
      @post = post
      @patch = patch
    end

    def to_html = with_marks("#{view}\n#{note}")

    private

    def view
      byline = ->(name) { I18n.t("git_patches.byline", name: name) }
      PatchView.new(@patch, byline: byline, notice: I18n.t("git_patches.too_long")).to_html
    end

    # A post has no ID, and so no address for its patch, the first time it is cooked.
    def note
      return if @post.id.nil? || !SiteSetting.git_patches_serve_files
      url = "#{Discourse.base_url}/git-patches/#{@post.id}.patch"
      ApplyNote.new(url, label: I18n.t("git_patches.file")).to_html
    end

    # Discourse marks characters that reverse text in what it cooks from Markdown.
    def with_marks(html)
      doc = Nokogiri::HTML5.fragment(html)
      PrettyText.strip_hidden_unicode_bidirectional_characters(doc)
      doc.to_html
    end
  end
end
