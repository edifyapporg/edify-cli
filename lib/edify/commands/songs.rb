module Edify
  module Commands
    class Songs < Thor
      include Writes

      SONG_TYPES = %w[opening_hymn sacrament_hymn congregational_hymn musical_number closing_hymn].freeze
      # `songs set` options, by the song type each sets.
      SET_OPTIONS = {
        "prelude" => "prelude",
        "opening" => "opening_hymn",
        "sacrament" => "sacrament_hymn",
        "congregational" => "congregational_hymn",
        "musical_number" => "musical_number",
        "closing" => "closing_hymn",
        "postlude" => "postlude",
      }.freeze
      # The value that removes a type's songs.
      NONE = "none".freeze
      WRITE_FORBIDDEN = "Changing songs needs a bishopric or music role in Edify.".freeze

      def self.exit_on_failure?
        true
      end

      desc "recent", "List the hymns sung recently, most sung first"
      long_desc <<~DESC
        Lists the hymns your unit has sung in sacrament meeting over the last --weeks weeks, ending today: most sung
        first, then most recently sung, with the types each was sung as. Prelude and postlude are not counted.
      DESC
      option :weeks, type: :numeric, desc: "How many weeks back to count (1-104, default 12)"
      option :limit, type: :numeric, desc: "Most hymns to list (1-200, default 50)"
      option :song_type, enum: SONG_TYPES, desc: "Count only songs sung as this type"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def recent
        body = api_get("songs/recent", weeks: options[:weeks], limit: options[:limit], song_type: options[:song_type])
        return print_json(body) if options[:json]

        say heading(body)
        songs = body.fetch("songs")
        return say("Nothing sung in that time.") if songs.empty?

        rows = songs.map { |s| [s["title"], s["times_sung"], s["last_sung"], s["song_types"].join(", ")] }
        say Table.render(%w[TITLE TIMES LAST_SUNG TYPES], rows)
      end

      desc "set", "Set or remove a meeting's songs by type (shows a preview unless --commit)"
      long_desc <<~DESC
        Sets the songs of your unit's meeting on --meeting (YYYY-MM-DD), by type. Each option takes a hymn number (looked
        up in the hymnbook, with or without #), a title, several of them for several songs of that type (--prelude
        1001 "Air on the G String", in program order), or "none" to remove that type's songs. For --opening,
        --sacrament, --congregational and --closing, a hymn's whole title is stored with its number ("how firm a
        foundation" becomes "How Firm a Foundation #85"), and the preview notes a title that matches no hymn, or
        several. Other titles, and every title for --prelude, --musical-number and --postlude, are stored as given.
        A value replaces every song of its type; types not given stay as they are. Find a hymn's number with
        `edify hymns search`.

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :meeting, required: true, desc: "The meeting's date, YYYY-MM-DD"
      SET_OPTIONS.each_key do |name|
        option name, type: :array, desc: "#{name.tr('_', ' ').capitalize}: hymn numbers or titles, or none"
      end
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def set
        check_date!(:meeting, options[:meeting])
        songs = SET_OPTIONS.filter_map { |name, type| [type, song_value(name, options[name])] if options.key?(name) }
        raise Thor::Error, "Give at least one song type, such as --opening 2." if songs.empty?

        body = api_write(:put, "meetings/#{options[:meeting]}/songs", { songs: songs.to_h },
                         messages: { "forbidden" => WRITE_FORBIDDEN })
        print_write(body)
      end

      private

      # @return [String, Array<String>, nil] one value, several, or nil to remove the type's songs
      def song_value(name, values)
        return nil if values == [NONE]
        if values.include?(NONE)
          raise Thor::Error, "--#{name.tr('_', '-')} takes \"none\" on its own, to remove that type's songs."
        end

        values.one? ? values.first : values
      end

      def heading(body)
        type = body["song_type"] ? " (#{body['song_type']} only)" : ""
        "Sung since #{body['since']}, the last #{body['weeks']} weeks#{type}:"
      end
    end
  end
end
