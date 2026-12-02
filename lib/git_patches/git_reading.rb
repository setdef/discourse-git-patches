# frozen_string_literal: true

module GitPatches
  # What Git reads in an email: the values that `git am` makes a commit of, as Git
  # hands them over. `git am` makes the same commit of two emails in which Git
  # reads the same.
  #
  # message: the message below the subject.
  # changes: the bytes that Git applies: the `---` line, any notes, the diffstat, and
  # the diff. The rest is text.
  GitReading =
    Data.define(:name, :address, :date, :subject, :message, :changes) do
      # info: the lines that `git mailinfo` prints.
      # message, changes: what it writes in its two files.
      def self.of(info:, message:, changes:)
        values = values_in(info.b)
        new(
          name: utf8(values["Author"]),
          address: utf8(values["Email"]),
          date: utf8(values["Date"]),
          subject: utf8(values["Subject"]),
          message: whole_lines(utf8(message)),
          changes: changes.b,
        )
      end

      # Git prints a subject of several lines as several subjects.
      def self.values_in(info)
        lines = info.split("\n").map { |line| line.partition(": ") }
        values = lines.group_by(&:first).transform_values { |each| each.map(&:last).join("\n") }
        values.default = ""
        values
      end

      # git am puts the line break there.
      def self.whole_lines(text) = text.empty? || text.end_with?("\n") ? text : "#{text}\n"

      def self.utf8(bytes) = bytes.dup.force_encoding(Encoding::UTF_8)
      private_class_method :values_in, :whole_lines, :utf8

      # Whether all of it but the changes is UTF-8.
      def text? = to_h.values.all?(&:valid_encoding?)
    end
end
