module Edify
  module Commands
    class Meetings < Thor
      include Helpers
      include MeetingDisplay

      def self.exit_on_failure?
        true
      end

      desc "list", "List meetings and their speakers"
      long_desc <<~DESC
        Lists your unit's meetings from --from (default today) through --to (default 84 days later; at most 366 days
        in all), earliest first, with each meeting's type and speakers.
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

        rows = meetings.map { |m| [m["date"], humanize(m["meeting_type"]), m["speakers"].join("; ")] }
        say Table.render(%w[DATE TYPE SPEAKERS], rows)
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
    end
  end
end
