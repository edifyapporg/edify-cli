module Edify
  module Commands
    class Speakers < Thor
      include Helpers

      def self.exit_on_failure?
        true
      end

      desc "stale", "List members who have not spoken recently, longest-waiting first"
      long_desc <<~DESC
        Lists members of your unit who have not spoken in sacrament meeting for --months months, or never have,
        longest-waiting first. Members already scheduled to speak, and members whose invitations are paused, are
        left out. Shows names, gender, age group, band and last-talk dates only.

        --group narrows the list to an age group (primary, youth or adult); a quorum or class (deacons, teachers,
        priests, builders_of_faith, messengers_of_hope, gatherers_of_light); young adults (young_adults_18_24,
        young_adults_25_29, or young_adults for both); or a decade from 30s up, such as 70s. Separate several with
        commas: --group deacons,gatherers_of_light. Edify checks the value, so new bands work without a CLI update.

        --gender male or --gender female narrows the list, with or without --group, before --limit applies: for a
        sister in her 70s, --group 70s --gender female.
      DESC
      option :months, type: :numeric, desc: "How many months counts as stale (1-120, default 12)"
      option :limit, type: :numeric, desc: "Most members to list (1-200, default 25)"
      option :group, desc: "Only these age groups or bands, separated by commas, e.g. deacons,70s"
      option :gender, desc: "Only male or female members"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def stale
        body = api_get("speakers/stale", months: options[:months], limit: options[:limit], group: options[:group],
                                         gender: options[:gender])
        return print_json(body) if options[:json]

        say heading(body)
        speakers = body.fetch("speakers")
        return say("Nobody to list.") if speakers.empty?

        rows = speakers.map { |s| [s["name"], s["gender"], s["group"], s["band"], s["last_talk_date"] || "never"] }
        say Table.render(%w[NAME GENDER GROUP BAND LAST_TALK], rows)
      end

      private

      def heading(body)
        "Not spoken since #{body['spoken_before']}, the last #{body['months']} months#{filters(body)}:"
      end

      # e.g. " (female: deacons or gatherers_of_light only)". The groups are joined with "or", since a member in any
      # of them is listed.
      def filters(body)
        groups = body["group"]&.split(",")&.join(" or ")
        named = [body["gender"], groups].compact
        named.empty? ? "" : " (#{named.join(': ')} only)"
      end
    end
  end
end
