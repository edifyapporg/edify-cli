module Edify
  module Commands
    # Prints a meeting as `edify meetings show` does, for that command and for the meeting a write answers with.
    module MeetingDisplay
      CONTRIBUTOR_LABELS = {
        "presider" => "Presiding",
        "conductor" => "Conducting",
        "chorister" => "Chorister",
        "organist" => "Organist",
        "opening_prayer" => "Opening prayer",
        "closing_prayer" => "Closing prayer",
      }.freeze

      private

      # @param meeting [Hash] a meeting as the API serializes it
      def print_meeting(meeting)
        say "#{meeting['date']}  #{humanize(meeting['meeting_type'])}"
        say "Scheduler: #{meeting['scheduler'] || 'unassigned'}" if meeting.key?("scheduler")
        say_section("Program", contributor_lines(meeting["contributors"]))
        say_section("Talks", meeting["talks"].map { |t| talk_line(t) })
        say_section("Songs", meeting["songs"].map { |s| song_line(s) })
      end

      def contributor_lines(contributors)
        CONTRIBUTOR_LABELS.filter_map { |key, label| "#{label}: #{contributors[key]}" if contributors[key] }
      end

      def talk_line(talk)
        details = [talk["purpose"], talk["topic"] && "\"#{talk['topic']}\""].compact
        [talk["speaker"], *details].join(" - ")
      end

      def song_line(song)
        "#{humanize(song['song_type'])}: #{song['title']}"
      end

      def say_section(title, lines)
        say ""
        say "#{title}:"
        say(lines.empty? ? "  (none)" : lines.map { |line| "  #{line}" }.join("\n"))
      end

      def humanize(value)
        value.to_s.tr("_", " ").capitalize
      end
    end
  end
end
