# frozen_string_literal: true

require "yaml"
require_relative "version_line"

# The files that .config/cutter.yml lists as stating the version. Cutter releases
# nothing while one of them can't take the next version, and CI stays green, so this
# class finds those faults before a push.
class VersionFiles
  SETTINGS = ".config/cutter.yml"
  STOPS = "so the next release would stop."

  quoted = { "before" => '"version": "', "after" => '"' }
  toml = { "before" => 'version = "', "after" => '"' }
  locked = toml.merge("below" => 'name = "NAME"')
  # The lines of each kind of file that Cutter knows by name, in which NAME stands
  # for the package's name, from Declarations in Cutter's release reference.
  KINDS = {
    "version.rb" => [{ "before" => 'VERSION = "', "after" => '"' }],
    "gemspec" => [{ "before" => ".version = '", "after" => "'" }],
    "package.json" => [quoted],
    "Cargo.toml" => [toml.merge("below" => "[package]")],
    "pyproject.toml" => [toml.merge("below" => "[project]")],
    "Gemfile.lock" => [
      { "before" => "    NAME (", "after" => ")" },
      { "before" => "  NAME (", "after" => ")", "below" => "CHECKSUMS" },
    ],
    "Cargo.lock" => [locked],
    "uv.lock" => [locked],
    "package-lock.json" => [quoted, quoted.merge("below" => '"": {')],
  }.freeze
  NAMED = %w[Gemfile.lock Cargo.lock uv.lock].freeze
  TEXTS = %w[before after below].freeze

  # A file that the list has, with one line that states the version there.
  Stated =
    Data.define(:path, :line, :version) do
      def readable? = VersionLine::READABLE.match?(version.to_s)

      def example(shown = version) = line.example(shown)
    end

  # settings: what is in .config/cutter.yml.
  # files: the bytes of each file of the repository, by its path from the root.
  def initialize(settings, files)
    @settings = settings
    @files = files
  end

  # Returns what would stop the next release, each in words that say how to put it
  # right.
  def problems
    settings = YAML.safe_load(@settings.dup.force_encoding("UTF-8"))
    entries = settings["version-files"] if settings.is_a?(Hash)
    return [unlisted] unless entries.is_a?(Array)
    malformed = entries.filter_map.with_index(1) { |entry, number| malformed(entry, number) }
    return malformed unless malformed.empty?
    faults(entries.flat_map { |entry| stated(entry) })
  rescue Psych::Exception => error
    ["Cutter can't read #{SETTINGS}, so the next release would stop: #{error.message}"]
  end

  private

  def unlisted
    "#{SETTINGS} has no list under `version-files:`, so no release would write the version " \
      "into any file. Put the list back."
  end

  def malformed(entry, number)
    return if declares_a_line?(entry)
    "Entry #{number} under `version-files:` in #{SETTINGS} is one that Cutter can't use, so " \
      "the next release would stop. Give it `path`, then the text right before the version " \
      'as `before`, and right after it as `after` (`""` where the version ends its line).'
  end

  def declares_a_line?(entry)
    return false unless entry.is_a?(Hash) && entry.values.all?(String)
    return false unless entry.key?("path") && entry.values.grep(/[\r\n]/).empty?
    return false if entry.values_at("below", "name").include?("")
    entry.key?("kind") ? declares_a_kind?(entry) : declares_texts?(entry)
  end

  def declares_a_kind?(entry)
    keys = NAMED.include?(entry["kind"]) ? %w[path kind name] : %w[path kind]
    KINDS.key?(entry["kind"]) && entry.keys.sort == keys.sort
  end

  def declares_texts?(entry)
    (entry.keys - ["path", *TEXTS]).empty? && entry.key?("before") && entry.key?("after")
  end

  def lines(entry)
    return [VersionLine.new(entry)] unless entry.key?("kind")
    KINDS
      .fetch(entry["kind"])
      .map do |texts|
        named = texts.transform_values { |text| text.sub("NAME") { name(entry) } }
        # An older Bundler leaves out the CHECKSUMS section.
        VersionLine.new(named, optional: texts["below"] == "CHECKSUMS")
      end
  end

  # uv writes a project's name in lowercase, with a hyphen for each run of -, _, and .
  def name(entry)
    name = entry["name"].to_s
    entry["kind"] == "uv.lock" ? name.downcase.gsub(/[-_.]+/, "-") : name
  end

  def stated(entry)
    path = entry["path"]
    lines(entry).map { |line| Stated.new(path, line, @files[path]&.then { line.stated(it) }) }
  end

  def faults(stated)
    broken = stated.reject(&:readable?)
    return broken.map { |file| fault(file, usual(stated)) } unless broken.empty?
    disagreement(stated)
  end

  # The version that most lines state, to show in an example.
  def usual(stated)
    stated.select(&:readable?).map(&:version).tally.max_by(&:last)&.first || "1.2.3"
  end

  def fault(file, version)
    return missing(file, version) unless @files.key?(file.path)
    return unfound(file, version) unless file.version
    "#{file.path} states #{file.version} as the version, which Cutter can't read, #{STOPS} " \
      "Write three numbers there, as in #{file.example(version)}."
  end

  def missing(file, version)
    "#{file.path} is in #{SETTINGS}, and no ordinary file that Git tracks is there, #{STOPS} Put the file " \
      "back with #{file.example(version)} in it, or give its new path in #{SETTINGS}."
  end

  def unfound(file, version)
    "#{file.path} has lost the line that states the version, and the next release would stop " \
      "without it. It needs this exact text, with nothing added or changed around the " \
      "version: #{file.example(version)}."
  end

  # A version written by hand in every file, as 1.0.0 was, is no disagreement.
  def disagreement(stated)
    return [] if stated.map(&:version).uniq.size < 2
    listed = stated.map { |file| "  #{file.path}: #{file.example}" }
    [
      "The files state different versions, and the next release would stop while one of them " \
        "is ahead. Write the same version in each:\n#{listed.join("\n")}",
    ]
  end
end
