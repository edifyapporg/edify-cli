module Edify
  module Commands
    # Shared by the commands that change something. Every write sends dry_run, so Edify only previews it, unless
    # --commit is given; either way the command prints the changes and the meeting as it would be, or now is.
    module Writes
      include Helpers
      include MeetingDisplay

      # The options every write command takes: `option :commit, **COMMIT_OPTION`.
      COMMIT_OPTION = { type: :boolean, default: false,
                        desc: "Make the change; without it, only show a preview" }.freeze
      JSON_OPTION = { type: :boolean, default: false, desc: "Print the API's JSON instead of the summary" }.freeze
      READ_ONLY = "This API token can only read, so it can't change anything. Create a token with read and write " \
                  "access in Edify under Settings > API Tokens, then run `edify login` with it.".freeze
      MEMBER_MATCH_NOTES = {
        "none" => "no member has this name",
        "several" => "several members have this name",
      }.freeze
      HYMN_MATCH_NOTES = {
        "none" => "no hymn has this title, so it's kept as given; find its number with `%s`",
        "several" => "several hymns have this title, so it's kept as given; find the number to give with `%s`",
      }.freeze
      APOSTROPHES = /['\u2018\u2019]/

      private

      # @param method [Symbol] :post, :put, :patch or :delete
      # @param body [Hash] the write's parameters; dry_run is added
      # @param messages [Hash{String => String}] messages to show instead of the API's own, by error code
      # @param rewords [Hash{Regexp, String => String}] replacements that put the API's messages, written for API and
      #   MCP clients, in the CLI's terms, e.g. { /\Anew_position\b/ => "--new-position" }
      # @return [Hash] the API's response body
      def api_write(method, path, body, messages: {}, rewords: {})
        client.write(method, path, body.merge(dry_run: !options[:commit]))
      rescue Client::Error => e
        message = write_error_message(e, messages)
        raise Thor::Error, rewords.reduce(message) { |text, (api_terms, cli_terms)| text.sub(api_terms, cli_terms) }
      end

      def write_error_message(error, messages)
        return READ_ONLY if error.code == "insufficient_scope"

        message = error_message(error, messages)
        talk = error.details["talk"]
        talk ? "#{message}\nNow in position #{talk['position']}: #{talk_line(talk)}" : message
      end

      # @param body [Hash] the API's answer to a write: dry_run, changes, and either meeting (null once deleted) or,
      #   for a member's pause, pause
      def print_write(body)
        return print_json(body) if options[:json]

        changes = body.fetch("changes")
        if changes.empty?
          say "Nothing to change: #{unchanged(body)}."
        else
          say(body["dry_run"] ? "Preview (nothing changed yet):" : "Done:")
          changes.each { say "  #{change_line(it)}" }
        end
        meeting = body["meeting"]
        if meeting
          say ""
          print_meeting(meeting)
        end
        say "\nRun the same command with --commit to make these changes." if body["dry_run"] && changes.any?
      end

      def change_line(change)
        record = change["record"]
        before, after = change.values_at("before", "after")
        dated = record == "talk" && before && after && before["date"] != after["date"]
        before = describe(record, before, dated: dated)
        after = describe(record, after, dated: dated)
        line = case change["action"]
               when "update"
                 case record
                 when "meeting" then meeting_change(change)
                 when "member_pause" then pause_change(change)
                 else "Change #{record}: #{before} -> #{after}"
                 end
               when "create" then "Add #{record}: #{after}"
               else "Remove #{record}: #{before}"
               end
        note = MEMBER_MATCH_NOTES[change["member_match"]] || hymn_note(change)
        note ? "#{line} (#{note})" : line
      end

      def hymn_note(change)
        note = HYMN_MATCH_NOTES[change["hymn_match"]]
        note && format(note, hymns_search_command(change.dig("after", "title")))
      end

      # The `edify hymns search` command that finds a title. Hymn search ignores case, drops apostrophes and reads
      # other punctuation as a space, so the words can be plain letters and digits that need no shell quoting.
      def hymns_search_command(title)
        words = title.to_s.downcase.gsub(APOSTROPHES, "").gsub(/[^[:alnum:]]+/, " ").strip
        "edify hymns search #{words}".strip
      end

      # A changed meeting, one line per field that changes, since a change to a contributor alone would otherwise
      # look the same before and after.
      def meeting_change(change)
        before = meeting_fields(change["before"])
        after = meeting_fields(change["after"])
        lines = after.filter_map do |label, value|
          "\n    #{label}: #{before[label]} -> #{value}" unless before[label] == value
        end
        "Change meeting #{change.dig('after', 'date')}:#{lines.join}"
      end

      def unchanged(body)
        pause = body["pause"]
        return "the meeting is already that way" unless pause

        member = pause["member"]
        pause["paused_until"] ? "#{member} is already #{pause_state(pause)}" : "#{member} isn't paused"
      end

      def pause_change(change)
        "Change invitation pause for #{change.dig('after', 'member')}: #{pause_state(change['before'])} -> " \
          "#{pause_state(change['after'])}"
      end

      # @param pause [Hash] a member's name and paused_until, the last day of the pause, or null for none
      def pause_state(pause)
        pause["paused_until"] ? "paused until #{pause['paused_until']}" : "not paused"
      end

      # @return [Hash{String => String}] a meeting's type, scheduler and contributors, by label
      def meeting_fields(meeting)
        contributors = meeting.fetch("contributors", {})
        { "Type" => humanize(meeting["meeting_type"]), "Scheduler" => meeting["scheduler"] || "unassigned",
          **CONTRIBUTOR_LABELS.to_h { |key, label| [label, contributors[key] || "(none)"] } }
      end

      # @param dated [Boolean] whether to show a talk's date, for a talk moved to another meeting
      def describe(record, fields, dated: false)
        return if fields.nil?

        case record
        when "talk" then "#{"#{fields['date']} #" if dated}#{fields['position']}. #{talk_line(fields)}"
        when "song" then song_line(fields)
        when "meeting"
          "#{fields['date']} #{humanize(fields['meeting_type'])}, scheduler #{fields['scheduler'] || 'unassigned'}"
        else fields.to_json
        end
      end

      # A position must be a whole number from 1, checked before any request.
      # @param name [Symbol] the option's name, e.g. :new_position
      def check_position!(position, name = :position)
        return if position.is_a?(Integer) && position.positive?

        raise Thor::Error, "--#{name.to_s.tr('_', '-')} must be a whole number from 1."
      end
    end
  end
end
