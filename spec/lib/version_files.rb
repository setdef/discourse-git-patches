# frozen_string_literal: true

require "yaml"
require_relative "version_line"

# The files that .config/cutter.yml lists as stating the version. Cutter releases
# nothing while one of them can't take the next version, and CI stays green, so this
# class finds those faults before a push.
class VersionFiles
  SETTINGS = ".config/cutter.yml"
  STOPS = "so the next release would stop."

  # settings: what is in .config/cutter.yml.
  # files: the bytes of each file of the repository, by its path from the root.
  def initialize(settings, files)
    @settings = settings
    @files = files
  end

  # Returns what would stop the next release, or keeps this check from telling, each
  # in words that say how to put it right.
  def problems
    entries = listed
    return [unknown_list] unless entries
    lines = entries.map { |entry| VersionLine.of(entry) }
    unknown =
      lines.each.with_index(1).filter_map { |line, number| unknown_entry(number) unless line }
    return unknown unless unknown.empty?
    faults(lines.to_h { |line| [line, @files[line.path]&.then { |text| line.stated(text) }] })
  rescue Psych::Exception => error
    ["Cutter can't read #{SETTINGS}, so the next release would stop: #{error.message}"]
  end

  private

  def listed
    settings = YAML.safe_load(@settings.dup.force_encoding("UTF-8"))
    entries = settings["version-files"] if settings.is_a?(Hash)
    entries if entries.is_a?(Array)
  end

  def unknown_list
    "`version-files:` in #{SETTINGS} is missing, or in a form that this check doesn't know. " \
      "Make it a list of entries, each with `path`, `before`, and `after`."
  end

  def unknown_entry(number)
    "Entry #{number} under `version-files:` in #{SETTINGS} is in a form that this check doesn't " \
      "know, so it can't tell whether the next release would work. Give the entry `path`, " \
      "`before`, and `after`, each as text on one line, and no other key. `before` is the text " \
      'right before the version, and `after` the text right after it (`""` where the version ' \
      "ends its line)."
  end

  # stated: what each line states as the version, or nil.
  def faults(stated)
    broken = stated.reject { |_line, version| VersionLine.readable?(version) }
    return disagreement(stated) if broken.empty?
    example = stated.values.find { |version| VersionLine.readable?(version) } || "1.2.3"
    broken.map { |line, version| fault(line, version, example) }
  end

  def fault(line, version, example)
    return missing(line, example) unless @files.key?(line.path)
    return unfound(line, example) unless version
    "#{line.path} states #{version} as the version, which Cutter can't read, #{STOPS} " \
      "Write three numbers there, as in #{line.example(example)}."
  end

  def missing(line, example)
    "#{line.path} is in #{SETTINGS}, and no ordinary file that Git tracks is there, #{STOPS} " \
      "Put the file back with #{line.example(example)} in it, or give its new path in #{SETTINGS}."
  end

  def unfound(line, example)
    "#{line.path} has lost the line that states the version, and the next release would stop " \
      "without it. It needs this exact text, with nothing added or changed around the " \
      "version: #{line.example(example)}."
  end

  # A version written by hand in every file, as 1.0.0 was, is no disagreement.
  def disagreement(stated)
    return [] if stated.values.uniq.size < 2
    listed = stated.map { |line, version| "  #{line.path}: #{line.example(version)}" }
    [
      "The files state different versions, and the next release would stop while one of them " \
        "is ahead. Write the same version in each:\n#{listed.join("\n")}",
    ]
  end
end
