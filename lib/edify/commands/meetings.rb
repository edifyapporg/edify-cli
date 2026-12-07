module Edify
  module Commands
    class Meetings < Thor
      include Writes

      MEETING_TYPES = %w[
        sacrament_meeting testimony_meeting ward_conference stake_conference general_conference primary_program
        musical_testimony
      ].freeze
      CREATE_FORBIDDEN = "Creating meetings needs a bishopric, clerk or music role in Edify.".freeze
      DELETE_FORBIDDEN = "Deleting meetings needs a bishopric or clerk role in Edify.".freeze
      UPDATE_FORBIDDEN = "Changing a meeting needs a bishopric, clerk or music role in Edify, and changing its " \
                         "scheduler needs a bishopric or clerk role.".freeze
      # The options `meetings update` takes for who takes part, as the API names them.
      CONTRIBUTORS = {
        presider: "Who presides", conductor: "Who conducts", chorister: "Who leads the music",
        organist: "Who plays the organ", opening_prayer: "Who gives the opening prayer",
        closing_prayer: "Who gives the closing prayer"
      }.freeze

      def self.exit_on_failure?
        true
      end

      desc "list", "List meetings and their speakers"
      long_desc <<~DESC
        Lists your unit's meetings from --from (default today) through --to (default 84 days later; at most 366 days
        in all), earliest first, with each meeting's type, scheduler, number of songs and speakers. `edify meetings
        show DATE` lists a meeting's songs.
      DESC
      option :from, desc: "First date, YYYY-MM-DD (default today)"
      option :to, desc: "Last date, YYYY-MM-DD (default 84 days after --from)"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def list
        check_date!(:from, options[:from]) if options[:from]
        check_date!(:to, options[:to]) if options[:to]

        body = api_get("meetings", from: options[:from], to: options[:to])
        return print_json(body) if options[:json]

        say "Meetings from #{body['from']} through #{body['to']}:"
        meetings = body.fetch("meetings")
        return say("No meetings in that time.") if meetings.empty?

        rows = meetings.map do |m|
          [m["date"], humanize(m["meeting_type"]), m["scheduler"] || "unassigned", song_count(m["songs"]),
           m["speakers"].join("; ")]
        end
        say Table.render(%w[DATE TYPE SCHEDULER SONGS SPEAKERS], rows)
      end

      no_commands do
        # The songs are left to `meetings show`, since their titles would make the table too wide.
        def song_count(songs)
          count = Array(songs).size
          "#{count} #{count == 1 ? 'song' : 'songs'}"
        end
      end

      desc "show DATE", "Show one meeting: who takes part, its talks and its songs"
      long_desc <<~DESC
        Shows your unit's meeting on DATE (YYYY-MM-DD): its type and scheduler, who presides, conducts, leads the music
        and prays, its talks in order and its songs in program order.
      DESC
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of the summary"
      def show(date)
        check_date!(:date, date)

        body = api_get("meetings/#{date}", messages: { "not_found" => "No meeting on #{date}." })
        return print_json(body) if options[:json]

        print_meeting(body)
      end

      desc "create DATE", "Create a meeting (shows a preview unless --commit)"
      long_desc <<~DESC
        Creates your unit's meeting on DATE (YYYY-MM-DD), so its speakers and songs can be planned. --type is required:
        there is no default, so a fast Sunday or a conference is never made a sacrament meeting by mistake. --scheduler
        is the bishopric member who finds the speakers: "me", "unassigned", or a bishopric member's name; left out, it
        is you if you're in the bishopric, otherwise unassigned. A date that already has a meeting is refused.

        Without --commit, nothing is saved: the command shows what would be created.
      DESC
      option :type, required: true, enum: MEETING_TYPES, desc: "The kind of meeting"
      option :scheduler, desc: 'Who finds the speakers: "me", "unassigned" or a bishopric member\'s name'
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def create(date)
        check_date!(:date, date)

        meeting = { date: date, meeting_type: options[:type], scheduler: options[:scheduler] }.compact
        body = api_write(:post, "meetings", meeting, messages: { "forbidden" => CREATE_FORBIDDEN })
        print_write(body)
      end

      desc "update DATE", "Change a meeting's type, scheduler or who takes part (shows a preview unless --commit)"
      long_desc <<~DESC
        Changes your unit's meeting on DATE (YYYY-MM-DD). Only the options given change: --type, --scheduler, and who
        presides, conducts, leads the music, plays the organ and prays, by name (an empty name, such as
        --organist "", clears one). --scheduler takes "me", "unassigned" or a bishopric member's name; an unknown name
        is refused with a list of the names Edify accepts. The date can't change.

        Bishopric, clerk and music leaders can change a meeting; only the bishopric and clerks can change its
        scheduler, so a request from a music leader that includes --scheduler changes nothing.

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :type, enum: MEETING_TYPES, desc: "The kind of meeting"
      option :scheduler, desc: 'Who finds the speakers: "me", "unassigned" or a bishopric member\'s name'
      CONTRIBUTORS.each { |name, desc| option name, desc: "#{desc} (\"\" to clear)" }
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def update(date)
        check_date!(:date, date)
        fields = options.slice("type", "scheduler", *CONTRIBUTORS.keys.map(&:to_s))
        raise Thor::Error, "Give at least one field to change, such as --type or --organist." if fields.empty?

        changes = fields.to_h { |key, value| [key == "type" ? :meeting_type : key.to_sym, value] }
        messages = { "forbidden" => UPDATE_FORBIDDEN,
                     "not_found" => "No meeting on #{date}. Create it with `edify meetings create`." }
        print_write(api_write(:patch, "meetings/#{date}", changes, messages: messages))
      end

      desc "delete DATE", "Delete a meeting and its songs (shows a preview unless --commit)"
      long_desc <<~DESC
        Deletes your unit's meeting on DATE (YYYY-MM-DD), with its songs and who presides, conducts and prays. A meeting
        with talks can't be deleted: remove them first with `edify talks remove`. Running it again after a deletion is
        refused, since there's no meeting on that date any more.

        Without --commit, nothing is deleted: the command lists the meeting and each song that would go.
      DESC
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def delete(date)
        check_date!(:date, date)

        body = api_write(:delete, "meetings/#{date}", {}, messages: { "forbidden" => DELETE_FORBIDDEN })
        print_write(body)
      end
    end
  end
end
