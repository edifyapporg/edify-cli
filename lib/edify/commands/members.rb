module Edify
  module Commands
    class Members < Thor
      include Writes

      FORBIDDEN = "Member search needs a bishopric or clerk role in Edify, " \
                  "the same roles that see the Members page.".freeze
      PAUSE_FORBIDDEN = "Pausing invitations needs a bishopric role in Edify, as on a member's page.".freeze

      def self.exit_on_failure?
        true
      end

      desc "search QUERY", "Find members by name"
      long_desc <<~DESC
        Finds members of your unit whose name contains every word of QUERY, in any order and ignoring case. Names are
        recorded as "Last, First", so `edify members search jane smith` finds "Smith, Jane". Shows name, gender, age
        group, band (a quorum or class, young adults, or a decade such as 40s) and, while a member's speaking
        invitations are paused, the pause's last day; `--json` also gives when the pause was set and by whom.
      DESC
      option :limit, type: :numeric, desc: "Most members to list (1-100, default 25)"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def search(*words)
        raise Thor::Error, "Give part of a name to search for, e.g. `edify members search smith`." if words.empty?

        query = words.join(" ")
        body = api_get("members", q: query, limit: options[:limit], messages: { "forbidden" => FORBIDDEN })
        return print_json(body) if options[:json]

        members = body.fetch("members")
        return say("No members match \"#{body['query']}\".") if members.empty?

        rows = members.map { |m| [m["name"], m["gender"], m["group"], m["band"], m["paused_until"]] }
        say Table.render(%w[NAME GENDER GROUP BAND PAUSED_UNTIL], rows)
      end

      desc "pause NAME", "Pause a member's speaking invitations (shows a preview unless --commit)"
      long_desc <<~DESC
        Pauses speaking invitations for the member named NAME, as the Pause Invitations buttons on a member's page do:
        the member is left out of `edify speakers stale` until the pause ends. NAME is one argument, written exactly as
        `edify members search` shows it ("Smith, Jane" in quotes), ignoring case. --until is the last day of the pause:
        after today and at most two years ahead. Pausing a member again replaces the date. Needs a bishopric role.

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :until, required: true, desc: "The pause's last day, YYYY-MM-DD"
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def pause(name)
        check_date!(:until, options[:until])

        print_write(pause_write(name, options[:until]))
      end

      desc "resume NAME", "End the pause on a member's speaking invitations (shows a preview unless --commit)"
      long_desc <<~DESC
        Ends the pause on speaking invitations for the member named NAME, written exactly as `edify members search`
        shows it ("Smith, Jane" in quotes), ignoring case. A member who isn't paused is left as is. Needs a bishopric
        role.

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def resume(name)
        print_write(pause_write(name, nil))
      end

      private

      # Edify's messages name the API's field and the MCP tool, so they are put in the CLI's terms.
      def pause_write(name, paused_until)
        rewords = { /\Apaused_until\b/ => "--until", "Use search_members" => "Use `edify members search`" }
        api_write(:post, "members/pause", { member: name, paused_until: paused_until },
                  messages: { "forbidden" => PAUSE_FORBIDDEN }, rewords: rewords)
      end
    end
  end
end
